# libpearl

The **presentation library** for Pearl and Pearl-style GTK4 applications — the
libadwaita analogue for the Aqueous/Pearl design language. It provides the
component widgets, the scoped Material stylesheet, the symbolic icon set, a
style manager, and the read-only appearance contract. It is **GTK-only**: no
theme authoring, no compositor or shell IPC.

Sibling packages (separate concerns, separate `build.zig.zon`):

| Package | Path | Role |
| --- | --- | --- |
| **libpearl** | `.` | presentation: widgets, stylesheet, `Style`, `Snapshot`, contracts |
| **pearl-themes** | `themes/` | theme engine: packages, matugen, application profiles, publication |
| **libpearl-i18n** | `i18n/` | dependency-free i18n primitives (MO catalogs, format, locale, plural) |

Pearl (the shell) consumes all three; a standalone GTK app needs only libpearl
(plus libpearl-i18n if it uses the translation helpers).

## Modules

- `libpearl` — the core module. `theme` (13-role `Palette`, dark/light defaults,
  `scopedCss`/`cssVar`, style `Tokens`, the bounded component CSS grammar,
  `package_model` contract), `widgets` (floating constructors: card, tile, pill,
  menuItem, section, slider, status, disclosure, formRow, clamp, flow…),
  `Style` (component provider + root-scope contract), `scope`, `init`,
  `appearance.Snapshot`, `selection`, `wire`, `util`, `safe_text`.

## Quick start

```zig
const pearl = @import("libpearl");

pub fn main() void {
    gtk.init();
    pearl.init();                       // register the /org/libpearl bundle
    const display = gdk.Display.getDefault().?;
    var style = pearl.Style.init(display); // also adds the bundled icons
    defer style.deinit();

    const win = gtk.ApplicationWindow.new(app).as(gtk.Window);
    style.apply(win.as(gtk.Widget));    // adds pearl-root + active scope class

    const card = pearl.widgets.card();
    card.append(pearl.widgets.label("Title", "pearl-card-title").as(gtk.Widget));
    win.setChild(pearl.widgets.clamp(680, card.as(gtk.Widget)));
    win.present();
}
```

See `src/demo.zig` (`zig build demo`) for a complete standalone example.

## Scope contract

Every toplevel carries `pearl-root` plus a palette scope (`pearl-dark`,
`pearl-light`, `pearl-custom`). Component selectors are `.pearl-root.$scope …`;
`$scope` is substituted by `theme.scopedCss`. Provider priorities (low→high):
599 native GTK theme, 600 blur/base (APPLICATION), 800 the user's `gtk.css`
(USER), **801 library component (`Style`)**, 802 per-widget overrides.
Components sit above USER so a desktop's `gtk.css` cannot restyle them.

## Compatibility

CSS class names (`pearl-card`, `pearl-tile`, `settings-*`) and `--pearl-*`
custom properties are stable; community theme packages and existing sheets keep
working. The resource bundle lives under `/org/libpearl`.

An app can tune the controls without overriding their rules by setting these
on its root widget; each falls back to the default shown:

| property | default | used by |
| --- | --- | --- |
| `--pearl-radius-small` | `4px` | checks, badges, inner details |
| `--pearl-radius-field` | `8px` | entries, spin buttons, rows, menu items |
| `--pearl-radius-control` | `12px` | buttons, tabs, linked groups |
| `--pearl-radius-surface` | `20px` | cards, popovers, lists, panels |
| `--pearl-success`, `--pearl-warning` | green and amber toward the text color | success and warning labels, entries, buttons, level bars |
| `--pearl-button-padding` | `6px 12px` | buttons |
| `--pearl-button-min-height` | `18px` | buttons |
| `--pearl-entry-padding` | `0 10px` | entries |
| `--pearl-entry-min-height` | `30px` | entries |
| `--pearl-control-outline` | `transparent` | button borders |
| `--pearl-checked-bg`, `--pearl-checked-fg` | primary-container, on-container | checked and toggled buttons |

## Layers

`style.addLayer(.shelly)` adds an app's layout sheet over the components, in
its own provider at USER + 3 so it also sits above an app sheet at USER + 2.
`apply` tags windows with the layer's class (`pearl-shelly`) and every layer
rule is scoped to it, so other windows never match. Layers read the palette
roles; the Shelly layer also reads `--pearl-success` and `--pearl-warning`
from the app.

`style.setWidgets(false)` hands GTK's stock widgets back to the desktop's GTK
theme, for an app mode that follows it. The component sheet unloads except for
the status colors layers read; the palette variables and layers stay. Applied
windows carry `pearl-native`, and layer rules that restyle stock widgets
(fonts, links, selection, focus rings, popover and menu buttons) skip it.

## Build

```sh
zig build test     # core tests
zig build demo     # run the standalone demo
```

Requires Zig 0.17.1 and GTK4 (tested 4.24). The pinned Ghostty `zig-gobject`
bindings provide the GTK types.
