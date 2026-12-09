# pearl-themes

The **theme engine** for the Pearl ecosystem: declarative theme packages,
dynamic Material color generation (matugen), application-profile rendering, and
offline publication. It is a reusable library consumed by the Pearl shell, the
`pearl-themes` CLI, and Settings — **not** a general presentation library (that
is libpearl).

Depends on **libpearl** for the contracts (`Palette`, `Tokens`, `package_model`,
`selection`). Shell orchestration (preferences-file reading, request dispatch,
session-owned async jobs) stays in Pearl; this package holds the pure operations.

## Contents

- **Packages**: `package`, `catalog`, `discovery`, `install`, `assets`,
  `asset_store`, `snapshots`, `resolve`, `github`, `repository`, `publishing`,
  `archive_writer`, `publication`.
- **Profiles**: `matugen_profiles`, `application_adapters`, `application_profiles`,
  `theme_provider`, `generator`, `qt`, `vscode_theme`, `material` (+ data).
- **Support**: `io` (bounded file I/O + safe `directory`), `palette_file`,
  `palette_runtime`.

## Narrow inputs

Functions that need appearance take a narrow `Input` (e.g.
`theme_provider.Input{theme, matugen}`, `application_profiles.Input{theme,
matugen, wallpaper_path}`); the shell projects its `Preferences` onto these.
This keeps shell configuration out of the engine.

## Build

```sh
zig build test
```

Requires Zig 0.17.1, GTK4/GLib, and libpng/libarchive/libcurl (pinned headers in
`bindings/c/`). `test-hooks` and `community-theme-repository` are build options;
Pearl builds production (`test_hooks=false`) and instrumented (`true`) instances
per artifact.
