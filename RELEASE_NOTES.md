# libpearl release notes

## 🩹 v0.1.2: Safer theme profiles and a fix for older CPUs

libpearl 0.1.2 is a maintenance release focused on safety and compatibility. Theme profiles that can run commands now need your explicit selection instead of being picked silently by a theme's defaults, palette contrast behaves more predictably, and the shared core no longer faults on CPUs without SHA instructions, even when it was built on a machine that has them.

### 🛡️ Theme profiles that run code need your say-so

- **Explicit selection.** Applications whose generated config can execute commands (Starship, Ghostty, Kitty, Foot, Alacritty, WezTerm, Neovim, VS Code, Emacs) now require you to select a package-provided profile yourself. A theme's defaults can still choose profiles for apps whose config cannot run commands.
- **Earlier defaults are taken back.** When a default can no longer be applied, the engine marks the target unavailable with `ProfileSelectionRequired` instead of leaving output from an earlier default in place.
- **Starship re-checks its template.** Palette updates apply without another review only while the reviewed Starship profile and its templates stay the same; a changed template triggers a fresh review.
- **No reserved-id collisions.** Theme packages can no longer claim the `local` identifier reserved for your own profiles.

### 🎨 More predictable palettes and styles

- **Contrast picks the better target.** When adjusting a color to meet contrast, the engine now moves toward whichever of black or white actually contrasts more with the background.
- **Base16 backgrounds stay true.** The background slots (`base00`–`base02`) keep the surface colors instead of being altered for contrast, while text slots still get adjusted.
- **Palette updates are self-contained.** `Style.setPalette` copies its scope name and palette and retags windows it previously styled, so stale scope classes and borrowed memory cannot leak into the UI.
- **Reliable read results.** Theme file reads and the dispatch read operation copy their SHA-256 hash into the response arena instead of pointing at a stack value.
- **Rounded avatars.** The stylesheet ships a `.pearl-avatar-photo` rule for circular profile photos.

### ⚙️ Runs on every CPU

- **Runtime SHA-256 dispatch.** The shared core now selects its SHA-256 backend at runtime instead of from the build host's CPU features. A binary built on a SHA-NI machine (such as Comet Lake) no longer crashes with `SIGILL` on CPUs without SHA-NI. Set `PEARL_SHA256_BACKEND=software` to force the portable path for diagnostics.

### 📝 Docs

- **Provider priority corrected.** The README and style manager now document the real priority order: native GTK theme (599), blur/base (600, application), library components (601), per-widget overrides (602), with the user's `gtk.css` (800) above them all.

[Source on GitHub](https://github.com/Seafoam-Labs/libpearl) · [How Pearl consumes libpearl](https://github.com/Seafoam-Labs/pearl/blob/main/docs/LIBPEARL.md)

## 🧩 v0.1.1: One shared core, so a fix reaches every app at once

libpearl 0.1.1 is about how the toolkit ships, not how it looks. The theme engine and the widget runtime now live in a single shared core library that applications link against, instead of being copied into each app at build time. The practical win is simple: when libpearl gets a fix or a visual refresh, every installed app picks it up from one package update — no per-app rebuild, no waiting on each maintainer to catch up. Your desktop stays consistent, and updates land faster.

### 🔄 One update, every app

- **A shared core.** Apps link against `libpearl-1.so`. Updating the libpearl package updates the engine and the look for all of them at once — including apps that live outside the Pearl repository.
- **Nothing to rewrite.** The source-level Zig API is unchanged: widgets, styles, appearance contracts and the theme engine read exactly as they did in 0.1.0. Only where the code lives moved, so existing apps keep compiling as-is.
- **Your preferences still travel.** Dark or light, larger text, calmer motion, wallpaper-derived colors — the choices you make on the desktop continue to carry into every app that uses the toolkit.

### 📦 Made to be packaged

- **A proper dependency.** Pearl and the companion apps now declare libpearl as a package dependency rather than bundling it, so the package manager keeps one authoritative copy on your system.
- **Stable and nightly.** Devario recipes ship a stable edition and a nightly that follows a scheduled prerelease, so early adopters can track the engine between tags without building from source.
- **Visual updates without rebuilds.** The stylesheet and icons load from installed data, so a look-and-feel refresh can reach running apps without recompiling anything.

### 🛡️ Reliability you can check

- **A guarded boundary.** The core exports a frozen, gated set of symbols; anything unexpected fails the gate instead of silently shipping.
- **Same errors as before.** Exact error identities cross the shared boundary unchanged, so callers and tests see precisely the errors they always did — no vague "something went wrong".
- **Verified end to end.** All libpearl unit, facade and engine tests pass, alongside Pearl's headless session suites (components, matugen, theme packages/publishing/GitHub, appearance) and the Phyto, Dome and Coral companion apps.

### 🙏 Thanks

Thanks to everyone testing the shared core across the shell and the companion apps, and to the early nightly users whose reports shaped the boundary. Onward to 0.2.

[Source on GitHub](https://github.com/Seafoam-Labs/libpearl) · [How Pearl consumes libpearl](https://github.com/Seafoam-Labs/pearl/blob/main/docs/LIBPEARL.md)

## 🎨 libpearl v0.1.0: Pearl's look and feel, now shared with every app that wants it

If you've used the Pearl desktop, you know its feel: soft Material-style cards, calm colors drawn from your wallpaper, controls that stay readable in dark or light, at your text size, at your pace. Until now, that feel lived inside Pearl itself. With libpearl 0.1.0, it becomes a shared toolkit — the same styles, icons, ready-made controls and theme engine, packaged so other applications can wear the same look without reinventing it. It's our first public release, and we're keeping the version number humble while the toolkit settles in.

### 🌗 One look across your apps

- **The same face everywhere.** Apps built with libpearl share Pearl's cards, buttons, sliders, menus and icons, so moving between them feels like staying in one desktop instead of visiting strangers.
- **Your preferences, honored.** Dark or light, larger text, calmer motion — the choices you make on your desktop carry into every app that uses the toolkit, automatically.
- **Readable in any language.** Layouts and navigation icons adapt to right-to-left languages, and the translation groundwork ships alongside the visuals.

### 🖌️ Themes that travel

- **Colors from your wallpaper.** The theme engine behind Pearl's Appearance page — including colors generated from your wallpaper — now ships as its own piece, so other apps can join the same palette.
- **Themes for the apps you already use.** Editors, terminals, Qt apps and more can receive matching colors, just as they do from Pearl today.
- **A community shelf.** Themes shared through the Seafoam community repository work with the toolkit, not just with the shell.

### 🧰 A box of ready-made parts for app makers

- **Build with pieces, not from scratch.** Cards, tiles, switches, sliders, expandable sections, empty and error states — the controls Pearl uses are available as simple building blocks, with the styling already handled.
- **Install it like any other package.** libpearl arrives through your package manager like the rest of your system; a nightly edition follows the latest work for anyone who likes living closer to the edge.
- **See it before you commit.** A small demo app shows the whole toolkit running on its own — no desktop shell needed — so you can judge the look in one glance.

### ✅ Checked before it ships

- **Every release is tested.** The same automated checks that guard Pearl — including real desktop sessions — run against the toolkit before a version goes out, and every proposed change runs them too.
- **Fresh builds while you sleep.** A nightly build validates the day's work and publishes a preview only when something actually changed, so quiet days stay quiet.

### 🧭 What stays Pearl's job

libpearl handles how things look and how themes flow. The desktop session itself — logging in, locking, the bar and dock, talking to the compositor — remains part of Pearl, where it belongs. Apps get the look; Pearl keeps the desk.

[See the source on GitHub](https://github.com/Seafoam-Labs/libpearl) · [How Pearl uses libpearl](https://github.com/Seafoam-Labs/pearl/blob/main/docs/LIBPEARL.md)
