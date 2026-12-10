# libpearl release notes

## 🧩 v0.1.1: The theme engine moves into a shared core

libpearl 0.1.1 changes how the toolkit ships, not how it looks. The theme engine and widget runtime now live in a single shared core library that applications link against, instead of being compiled into each app separately. The practical win: a fix or a visual refresh in libpearl reaches every installed app from one package update — no per-app rebuild, no waiting on each maintainer.

### 🔄 One update, every app

- **A shared core.** Apps link `libpearl-1.so`; updating the libpearl package updates the engine and the look for all of them at once, including apps outside the Pearl repository.
- **Your code stays the same.** The source-level Zig API is unchanged — widgets, styles, appearance contracts and the theme engine read exactly as before. Only where the code lives moved.

### 🧱 Built to be packaged

- **A guarded boundary.** The core exports a frozen, gated symbol set; exact error identities cross the boundary unchanged, so callers and tests see the same errors as before.
- **Ready for the distro.** Devario recipes ship a stable and a nightly edition; the nightly tracks a scheduled prerelease so early adopters can follow the engine without waiting for a tag.

### ✅ Verified

- All libpearl unit, facade and engine tests pass, plus Pearl's headless session suites (components, matugen, theme packages/publishing/GitHub, appearance) and the Phyto/Dome/Coral companion apps.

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
