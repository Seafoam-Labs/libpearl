//! Client-side style manager: owns the library component provider and the root
//! scope contract, replacing per-surface ad-hoc CssProvider setup. The shell
//! keeps authority over the full appearance assembly (settings sheets, tokens,
//! custom CSS, font, wallpaper); this manages the component layer for any GTK
//! application. Call `pearl.init()` before `Style.init` so the bundle is present.
const std = @import("std");
const gtk = @import("gtk4");
const gdk = @import("gdk4");
const gio = @import("gio2");
const theme = @import("libpearl_pure").theme;
const a = std.heap.c_allocator;

/// Provider priority contract (low to high):
///   599 native GTK theme, 600 blur/base, 601 library component (this),
///   602 per-widget overrides, APPLICATION app-local sheets.
pub const component_priority: c_uint = 601;

/// Apply the root scope plus surface classes to a widget. Centralizes the
/// `pearl-root` convention shared by every Pearl surface; the component
/// provider itself is owned display-wide by the appearance authority.
pub fn scope(widget: *gtk.Widget, classes: []const [*:0]const u8) void {
    widget.addCssClass("pearl-root");
    for (classes) |class| widget.addCssClass(class);
}

pub const Style = struct {
    display: *gdk.Display,
    provider: *gtk.CssProvider,
    scope: [:0]const u8 = "pearl-dark",
    palette: theme.Palette = theme.dark,

    pub fn init(display: *gdk.Display) Style {
        const provider = gtk.CssProvider.new();
        gtk.StyleContext.addProviderForDisplay(display, provider.as(gtk.StyleProvider), component_priority);
        // Tier 1: installed icons override the embedded bundle when present;
        // GTK ignores search paths that do not exist.
        const icons = std.fs.path.join(a, &.{ @import("resources.zig").dataDir(), "icons" }) catch null;
        if (icons) |path| {
            defer a.free(path);
            const sentinel = a.dupeSentinel(u8, path, 0) catch null;
            if (sentinel) |s| {
                defer a.free(s);
                gtk.IconTheme.getForDisplay(display).addSearchPath(s);
            }
        }
        var self: Style = .{ .display = display, .provider = provider };
        self.refresh();
        return self;
    }

    /// Re-expand the component stylesheet (Tier 1 file or embedded) for the
    /// active scope/palette.
    pub fn refresh(self: *Style) void {
        const raw = @import("resources.zig").styleCss();
        const sheet = theme.scopedCss(a, raw, self.scope, self.palette) catch return;
        defer a.free(sheet);
        self.provider.loadFromString(sheet);
    }

    /// Tag a toplevel with the root scope so component selectors match.
    pub fn apply(self: *Style, widget: *gtk.Widget) void {
        widget.addCssClass("pearl-root");
        widget.addCssClass(self.scope);
    }

    pub fn setPalette(self: *Style, new_scope: [:0]const u8, palette: theme.Palette) void {
        self.scope = new_scope;
        self.palette = palette;
        self.refresh();
    }

    pub fn deinit(self: *Style) void {
        gtk.StyleContext.removeProviderForDisplay(self.display, self.provider.as(gtk.StyleProvider));
        self.provider.unref();
    }
};
