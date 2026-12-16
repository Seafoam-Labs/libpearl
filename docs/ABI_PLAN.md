# Tier 2-Z implementation plan: a Zig-only lockstep dynamic core for libpearl

Status: P0–P2 implemented and validated; P3 partially implemented (packaging,
CI, Tier 1 resources and system-core linkage validated; engine export deferred).
Goal: libpearl code and visual updates reach already-installed consumers
(Pearl, Phyto, Dome, Coral, and any distro-shipped app) without rebuilding
them, while keeping a native Zig API and avoiding a C ABI contract entirely.

The enabling fact: the distro already pins one Zig version for every Zig
package (`makedepends zig=0.17.1`). Tier 2-Z makes that pin an explicit
contract: **core and consumers are built with the same pinned Zig; toolchain
bumps are coordinated rebuilds.** Within that lockstep, a prebuilt core
shared library can be updated independently of its consumers.

Non-goals: C header / C ABI / GError / pkg-config / GObject introspection;
cross-Zig-version compatibility; out-of-distro binary consumers (upgrade
triggers in §9); changing the widget visual contract or the appearance wire
format.

## 1. Architecture

```
consumers (Zig == distro pin)
  └─ module "libpearl"  (facade: extern declarations + thin Zig wrappers,
       │                 shipped as source inside the libpearl package)
       └─ extern fn ──> libpearl-1.so.0  (prebuilt core, same pinned Zig)
                          ├─ init / scope / Style
                          ├─ widget constructors (GtkWidget* out)
                          ├─ appearance Snapshot + wire + selection
                          ├─ engine entry points (slice 3)
                          └─ runtime resources: /usr/share/libpearl/1/
                             (embedded GResource fallback inside the .so)
```

- The **core** is Zig, built as a shared library with the pinned Zig. Entry
  points are `export fn` (C calling convention at the machine level; no C
  code is written or shipped).
- The **facade** is a small Zig source module: `extern fn` declarations plus
  wrappers restoring today's ergonomic signatures (slices in, error unions
  out, comptime conveniences). Existing call sites keep compiling unchanged;
  that compatibility is an acceptance criterion.
- **Lockstep contract**: core and facade/consumers share the distro Zig pin.
  Layout stability within the pin is de facto for slices and guaranteed for
  `extern struct`; the facade carries comptime layout assertions (§6) so drift
  fails tests, not users. A Zig bump is a coordinated distro rebuild — the
  same event it is today under the source model.

## 2. Boundary contract

Restricted type vocabulary — nothing else crosses:
- opaque handles (`*PearlStyle`, `*PearlSnapshot`, `*PearlProfilesStatus`);
- `extern struct` mirrors for inputs/statuses (layouts frozen, asserted);
- slices (`[]const u8`, `[]const [*:0]const u8`) and sentinel strings;
- GTK/GLib C types already stable (`*gtk.Widget`, `*gdk.Display`, …);
- integers/bools; result codes as a frozen append-only `extern enum`.

Forbidden across the line: Zig error unions, optionals, normal (non-extern)
structs, comptime parameters, generics. The facade reintroduces all of these
consumer-side.

**Meaningful errors** (frozen at P0): fallible calls return a `PearlResult`
code (append-only: ok, invalid-document, io, integrity, catalog-changed,
profile-corrupt, network, unsupported, conflict, cancelled, …) and write an
optional human-readable message out-param (`?[*:0]const u8`, `g_free` by
caller). Engine calls additionally fill `PearlProfilesStatus`: one
`PearlTargetStatus` per application — application enum, state enum, result
code, detail string owned by the status — so failures say *which* consumer
failed and why, as Pearl's Appearance page shows today. Codes/states are
append-only; messages are never load-bearing for logic. The facade maps codes
back to Zig error sets and preserves messages.

**Ownership rules** (frozen at P0, unchanged from the A2 decision):
- returned allocated strings: `g_strdup`-allocated, caller `g_free`;
- static strings (icon names): `const`, no free, documented per function;
- opaque handles: freed only by their `pearl_*_deinit`, NULL-tolerant;
- strings inside a status handle: owned by the handle until its `deinit`;
- GTK objects: floating references, parent takes ownership (as today);
- inputs: borrowed, const, valid for the call; core copies what it retains.

**Versioning**: soname `libpearl-1.so.0`; `pearl_abi_version() u32` checked by
the facade at init; add-only signatures within ABI major 1; linker version
script `abi/pearl-1.map` (`{ global: pearl_*; local: *; };`); expected-export
list `abi/pearl-1.symbols` with a CI gate (additions pass, removals/changes
fail). Breaking change ⇒ ABI major bump ⇒ coordinated consumer rebuilds, the
distro's ordinary staging event.

**Threading**: all calls on the GTK main thread, as today; documented.

## 3. Export slices (order = churn × cheapness)

- **Slice 1 (P1)**: `init`, `scope`, `Style`, resources, `selection`,
  `Snapshot` + `wire`. Highest churn, least generic; palette expansion is
  already runtime code in `style_manager.zig`.
- **Slice 2 (P2)**: widget constructors — already runtime functions returning
  GTK pointers. Only `clamp(comptime maximum)` needs a runtime parameter; the
  facade keeps a comptime inline wrapper calling it. `readable` crosses under
  the string-ownership rule.
- **Slice 3 (P3)**: engine entry points — `theme_provider.capture/refreshColors`,
  `application_profiles.load/save/reconcileGuarded`, catalog/install/publish
  entries. `Input` structs get frozen `extern struct` mirrors
  (`PearlProviderInput`, `PearlProfilesInput`); snapshots cross as JSON (the
  wire format stays the contract); results as `PearlProfilesStatus` with
  per-target codes/messages. The engine ships inside the core .so (§9
  decision (a)). Deep internals stay private.
- Facade-only forever: `util`/`safe_text` and comptime conveniences.

## 4. Resources (Tier 1, folded into P1)

- Core installs `style.css` + icons to `/usr/share/libpearl/1/`; `pearl_init`
  loads from there when present, else registers the GResource embedded in the
  .so (standalone/demo and pre-install builds keep working).
- The installed `version` file gates the stylesheet: a build uses it only
  when it has the build's major and minor version and a patch at least as
  new. Palette roles are compiled into each build, so a new role (a
  `--pearl-*` variable or `$role$` token) waits for a minor release; patch
  releases carry visual fixes to already-installed apps.
- The CSS class/variable contract (`.pearl-root` scopes, `--pearl-*`) is a
  documented stable contract: additive-only within ABI major 1.
- Running apps restyle on restart or `pearl_style_refresh`; a file monitor is
  optional later.

## 5. Build and packaging

`libpearl/build.zig`:
- `addSharedLibrary(.{ .name = "pearl-1", .version = .{ .major = 0, .minor = 1,
  .patch = 0 } })` core, linking gtk4/glib/gio (+ png/archive/curl from slice 3),
  with the version script; installs lib + data dir.
- Facade module `libpearl` (root `src/facade.zig`, shipped as source in the
  same package) with `-Dsystem-core` (default false): false →
  `facade.linkLibrary(core)` in-tree; true →
  `linkSystemLibrary("pearl-1", .{})` against the installed soname. No
  pkg-config file needed; the soname is the link contract.
- Demo and tests link the core the same way. `zig build test` gains: facade
  compiles in both linkage modes; comptime layout assertions (§6); symbol-list
  gate; `pearl_abi_version` match.

Packages (Devario family, one package per variant — simpler than the C draft):
- `libpearl` — **single package**: runtime `.so`, data dir, and the facade
  source tree (consumers path-dep on the installed tree; the facade links the
  installed `.so`). Its `depends` carry the engine runtime libs (curl,
  libarchive, libpng) per §9 (a). Consumers declare it in **both** makedepends
  (facade source) and depends (runtime `.so`).
- `libpearl-nightly` — same shape, tracks the rolling `nightly` prerelease tag;
  `provides`/`conflicts` with the stable package as today.
- Pearl recipes: `prepare()` symlink points at the installed package tree;
  `-Dsystem-core=true` in recipe builds; the dev/launch-script path is
  unchanged (in-tree core build, nothing installed).

## 6. Layout and drift guards

- Every crossed `extern struct` has comptime assertions in facade tests:
  `@sizeOf` and `@offsetOf` for each field against frozen constants recorded
  at P0. Drift within the pin fails CI, not users.
- Slices cross only as `[]const u8` / string arrays; no slice-of-struct across
  the line (statuses use fixed-size arrays inside extern structs).
- The symbol gate plus `pearl_abi_version` catch signature/ABI drift; the
  layout assertions catch the de-facto-layout risk that lockstep accepts.

## 7. Phases and acceptance

- **P0 — contract freeze (S)**: extern declaration list, `PearlResult` codes,
  `PearlTargetStatus`/Input extern layouts + frozen size/offset constants,
  ownership rules, lockstep policy, map + symbols list, this doc approved.
  Acceptance: review sign-off; no behavior change.
- **P1 — core slice 1 + resources (M)**: shared lib builds; facade switches
  init/scope/Style/Snapshot/wire/selection to extern; Tier 1 loading lands.
  Acceptance: all existing Pearl/libpearl suites green unchanged; demo runs
  against the installed core; symbol + layout gates green.
- **P2 — widgets (M)**: constructors exported; `clamp` runtime-ized behind a
  comptime facade wrapper. Acceptance: components gallery pixel/behavior
  baseline unchanged; live launch-script session unchanged.
- **P3 — engine + packaging flip (M–L)**: slice 3 exports into the core;
  single-package shape lands; consumers' depends/makedepends flip; recipes
  `-Dsystem-core=true`; CI builds Pearl against the installed core.
  Acceptance: session suites green against the system core; **a core-only
  update demonstrably fixes/restyles an installed consumer without rebuilding
  it** — the distro property, tested explicitly.
- **P4 — optional**: file-monitor restyle; abidiff alongside the symbol gate;
  ABI-major bump playbook (staging rebuild list).

Effort: S ≈ half day, M ≈ 1–2 days, L ≈ 3–5 days. Total ≈ one working week to
P3 (less than the C-shaped draft: no header, no GError mapping, no pc, no
introspection, no Zig matrix).

## 8. What this buys the distro

One `libpearl` update flows code fixes and visuals to every installed
consumer, including future distro-shipped third-party apps; app authors keep
native Zig ergonomics through the facade; no C artifact or C ABI debt exists.
Zig toolchain bumps remain coordinated rebuilds — unchanged from today.

## 9. Decisions recorded, and upgrade triggers

- **Engine inside the core .so, one package** (decision (a)): simplicity until
  a reason to separate. Accepted trade-offs: widget-only consumers carry the
  engine runtime deps and loaded code; engine-driven ABI majors bump the single
  soname for everyone.
- **Lockstep over contractual ABI**: accepted because the distro already pins
  one Zig; de-facto layout risk bounded by §6 assertions.
- Triggers to revisit (each additive, not a break):
  - third-party widget-only apps objecting to the engine dep tax or attack
    surface → split engine into its own soname/package;
  - engine major-bump frequency dragging visual consumers into staging →
    same split;
  - an out-of-distro or polyglot binary consumer, or Zig-cadence pain →
    upgrade the boundary to a C-shaped stable ABI: hand-written `pearl.h` as
    contract, `GError**` with a registered error domain, `libpearl-1.pc`,
    facade becomes Zig bindings over the C core, optional GObject
    introspection; soname/symbol-gate machinery carries over unchanged.

## 10. Risks and mitigations

- *De-facto layout drift within the pin*: §6 comptime assertions + extern-only
  structs; CI fails on drift.
- *Lockstep bump coordination*: distro staging rebuild list (P4 playbook);
  identical to today's source-model bump cost.
- *Ownership/error-mapping bugs*: frozen rules + code table at P0; facade
  tests assert free paths and code→error mapping.
- *Breaking-change pressure*: add-only review rule + symbol gate; majors are
  deliberate, coordinated events.
- *Perf*: one indirection per call; negligible vs GTK allocation; measure in
  P2 gallery timings if desired.
- *Fallback duplication*: embedded GResource duplicates the data dir bytes
  (~small); accepted for standalone correctness.

## 11. Implementation status (this pass)

Done and validated:
- **P0**: `abi/pearl-1.map`, `abi/pearl-1.symbols` (44 exports, gate in
  `zig build test` via `scripts/abi-check.py`), frozen `PearlPalette`/struct
  layouts with comptime assertions, ownership rules, `PearlResult` codes.
- **P1**: core `libpearl-1.so.0` (`src/abi.zig`) + facade (`src/facade.zig`);
  init/scope/Style/resources/selection/Snapshot/wire cross or re-export; Tier 1
  installed data (`share/libpearl/1/`, `PEARL_LIBPEARL_DATA` override) with
  embedded fallback; facade test proves the override; Pearl's two runtime
  readers (`core/application.zig`, `config/service.zig`) use `styleCss()`.
- **P2**: all widget constructors exported; `clamp` runtime-ized with a
  comptime facade wrapper; `listSetup`/`listBind` cross as C callbacks.
- **P3 partial**: `-Dsystem-core` forwarded through pearl, pearl-themes and all
  subprojects (dependency-instance identity preserved); recipes build/check
  with `-Dsystem-core=true`; libpearl package ships `.so` + data + facade
  source + abi/scripts/docs; CI (libpearl and pearl) installs the core to a
  private prefix and runs tests against it.
- **Engine merged into the core (decision (a))**: `themes/src` moved to
  `libpearl/src/engine`, bindings/fixtures/profiles moved with it; the retired
  `pearl-themes` package is now a module (`pearl-themes`) provided by the
  libpearl build, rooted at `src/themes_root.zig`. Pure contracts are
  single-owned by a `libpearl_pure` module importable by core and facades
  alike (avoids duplicate-file module conflicts and the core↔facade link
  cycle). Engine files compile in two modes via `build_options.engine_impl`:
  true inside the core `.so`, false in the consumer-facing module where
  flipped functions dispatch through the boundary.
- **Flipped: all runtime stateful engine namespaces.** `io`, `theme_provider`,
  `application_profiles`, `assets`, `asset_store`, `catalog`, `install`,
  `discovery`, `github`, `repository`, `publishing`, `publication`,
  `palette_file`, `palette_runtime`, `snapshots`, `archive_writer`, `package`,
  `resolve`, plus struct methods (`install.Store`, `discovery.Discovery`,
  `publication.Gate/Guard`, `assets.Provider`). 107 exported symbols, gate
  green. Consumers now compile only types, pure/comptime helpers and thin
  dispatch wrappers — no engine implementation.
- **Error identity preserved**: the boundary returns an index into a global
  comptime error vocabulary (`dispatch.error_names`, derived from all libpearl
  src); `codeError` maps it back via `@field(anyerror, …)` so callers and tests
  see the exact original error (e.g. `InvalidThemePath`, `ThemeArchive`), not a
  coarse code.
- **Comptime-generic stays source by design**: `archive_writer.pack(anytype)`
  keeps its generic signature but converts to `[]const package.File` at the
  boundary; `package_model.parse`, `generator` and `Resolved.jsonStringify`
  are comptime hooks and remain source-shared (they cannot cross a stable ABI,
  same as Zig std).
- Validation: libpearl source+facade tests and ABI gate green; Pearl build and
  unit tests green in **both** linkage modes (in-tree static and installed
  system-core); phyto/dome/coral build+test green; session suites green
  (components, matugen, theme assets/publishing/packages/GitHub, appearance
  9/9) with only the known pre-existing file-chooser GVFS abort remaining.

Deviations from the draft, deliberate:
- Dev linkage is **static** (`pearl-1-static`) so in-tree binaries/tests are
  self-contained; the dynamic core is what installs and what `-Dsystem-core`
  links. The distro property is exercised via system-core builds.
- Palette roles cross as `PearlStr{ptr,len}` (not sentinel pointers) because
  `theme.Palette` roles are runtime-allocatable slices.
- `scope` converts fat `[:0]` slices to thin sentinel pointers in the facade
  (a naive ptrCast read slice lengths as pointers — caught by the session
  suite, fixed and covered by it).

Remaining (release / distro, not engine extraction):
- Engine runtime libs (curl/archive/png) join the libpearl package `depends`
  (already linked by the facade for the static-dev path); flip consumer
  recipes' `depends` accordingly when packaging the shared core.
- The explicit core-only-update distro property test (install core, rebuild a
  consumer once, then update core alone and observe the change) lands with the
  release/packaging step.
- Release sequence: commits/pushes, PR merge, `v0.1.1` tag, Shelly package
  builds — awaiting authorization.
