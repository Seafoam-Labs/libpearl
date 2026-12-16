//! Client-side style manager: owns the library component provider and the root
//! scope contract, replacing per-surface ad-hoc CssProvider setup. The shell
//! keeps authority over the full appearance assembly (settings sheets, tokens,
//! custom CSS, font, wallpaper); this manages the component layer for any GTK
//! application. Call `pearl.init()` before `Style.init` so the bundle is present.
const std = @import("std");
const gtk = @import("gtk4");
const gdk = @import("gdk4");
const gio = @import("gio2");
const gobject = @import("gobject2");
const theme = @import("libpearl_pure").theme;
const a = std.heap.c_allocator;

/// Provider priority contract (low to high):
///   599 native GTK theme, 600 blur/base (APPLICATION), 800 the user's
///   gtk.css (USER), 801 library component (this), 802 per-widget overrides.
///   Above USER so a desktop's gtk.css cannot restyle components.
pub const component_priority: c_uint = gtk.STYLE_PROVIDER_PRIORITY_USER + 1;
const applied_key = "pearl-style-applied";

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
    vars: *gtk.CssProvider,
    scope: [:0]const u8 = "pearl-dark",
    palette: theme.Palette = theme.dark,
    owned: ?std.heap.ArenaAllocator = null,

    pub fn init(display: *gdk.Display) Style {
        const vars = gtk.CssProvider.new();
        gtk.StyleContext.addProviderForDisplay(display, vars.as(gtk.StyleProvider), component_priority);
        const provider = gtk.CssProvider.new();
        gtk.StyleContext.addProviderForDisplay(display, provider.as(gtk.StyleProvider), component_priority);
        // A provider ignores the desktop's contrast preference unless bound to it; both are GTK 4.20.
        if (gtk.getMajorVersion() > 4 or gtk.getMinorVersion() >= 20)
            _ = gtk.Settings.getForDisplay(display).as(gobject.Object).bindProperty("gtk-interface-contrast", provider.as(gobject.Object), "prefers-contrast", .{ .sync_create = true });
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
        gtk.IconTheme.getForDisplay(display).addResourcePath("/org/libpearl/icons");
        var self: Style = .{ .display = display, .provider = provider, .vars = vars };
        self.refresh();
        return self;
    }

    /// Re-expand the component stylesheet (Tier 1 file or embedded) for the
    /// active scope/palette.
    pub fn refresh(self: *Style) void {
        const vars = theme.paletteVars(a, self.scope, self.palette) catch return;
        defer a.free(vars);
        self.reload(vars);
    }

    fn reload(self: *Style, vars: []const u8) void {
        const raw = @import("resources.zig").styleCss();
        const sheet = theme.scopedRules(a, raw, self.scope) catch return;
        defer a.free(sheet);
        self.loadVars(vars);
        self.provider.loadFromString(sheet);
    }

    fn loadVars(self: *Style, vars: []const u8) void {
        const z = a.dupeSentinel(u8, vars, 0) catch return;
        defer a.free(z);
        self.vars.loadFromString(z);
    }

    /// Tag a toplevel with the root scope so component selectors match.
    pub fn apply(self: *Style, widget: *gtk.Widget) void {
        widget.addCssClass("pearl-root");
        widget.addCssClass(self.scope);
        widget.as(gobject.Object).setData(applied_key, self);
    }

    /// Undo `apply`, for a window that switches to the desktop's own theme.
    pub fn remove(self: *Style, widget: *gtk.Widget) void {
        if (widget.as(gobject.Object).getData(applied_key) != @as(?*anyopaque, self)) return;
        widget.removeCssClass("pearl-root");
        widget.removeCssClass(self.scope);
        widget.as(gobject.Object).setData(applied_key, null);
    }

    /// Copies `new_scope` and `palette`, and moves toplevels tagged by this
    /// style's `apply` from the old scope class to the new one.
    pub fn setPalette(self: *Style, new_scope: [:0]const u8, palette: theme.Palette) void {
        var arena = std.heap.ArenaAllocator.init(a);
        const copy = own(arena.allocator(), new_scope, palette) catch {
            arena.deinit();
            return;
        };
        // paletteVars refuses values and scopes the stylesheet would reject.
        const vars = theme.paletteVars(a, copy.scope, copy.palette) catch {
            arena.deinit();
            return;
        };
        defer a.free(vars);
        const same_scope = std.mem.eql(u8, self.scope, copy.scope);
        self.retag(copy.scope);
        if (self.owned) |*old| old.deinit();
        self.owned = arena;
        self.scope = copy.scope;
        self.palette = copy.palette;
        if (same_scope) self.loadVars(vars) else self.reload(vars);
    }

    fn retag(self: *Style, new_scope: [:0]const u8) void {
        if (std.mem.eql(u8, self.scope, new_scope)) return;
        const windows = gtk.Window.getToplevels();
        var i: c_uint = 0;
        while (i < windows.getNItems()) : (i += 1) {
            const object: *gobject.Object = @ptrCast(@alignCast(windows.getItem(i) orelse continue));
            defer object.unref();
            const widget = gobject.ext.cast(gtk.Widget, object) orelse continue;
            if (widget.as(gobject.Object).getData(applied_key) != @as(?*anyopaque, self)) continue;
            if (widget.hasCssClass(self.scope) == 0) continue;
            widget.removeCssClass(self.scope);
            widget.addCssClass(new_scope);
        }
    }

    pub fn deinit(self: *Style) void {
        gtk.StyleContext.removeProviderForDisplay(self.display, self.provider.as(gtk.StyleProvider));
        self.provider.unref();
        gtk.StyleContext.removeProviderForDisplay(self.display, self.vars.as(gtk.StyleProvider));
        self.vars.unref();
        if (self.owned) |*arena| arena.deinit();
    }
};

const Owned = struct { scope: [:0]const u8, palette: theme.Palette };

fn own(allocator: std.mem.Allocator, scope_name: [:0]const u8, palette: theme.Palette) !Owned {
    var copy = palette;
    inline for (@typeInfo(theme.Palette).@"struct".field_names) |field| @field(copy, field) = try allocator.dupe(u8, @field(palette, field));
    return .{ .scope = try allocator.dupeSentinel(u8, scope_name, 0), .palette = copy };
}

test "setPalette copies its scope and palette" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var name = "pearl-light".*;
    var surface = "#ffffff".*;
    var palette = theme.light;
    palette.surface = &surface;
    const copy = try own(arena.allocator(), name[0.. :0], palette);
    name[0] = 'x';
    surface[1] = '0';
    try std.testing.expectEqualStrings("pearl-light", copy.scope);
    try std.testing.expectEqualStrings("#ffffff", copy.palette.surface);
}
