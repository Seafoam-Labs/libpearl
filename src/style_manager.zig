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
/// Layers sit above an app's own base sheet at `component_priority + 1`.
pub const layer_priority: c_uint = component_priority + 2;
pub const Layer = @import("resources.zig").Layer;
const applied_key = "pearl-style-applied";
/// Marks windows whose stock widgets the desktop's GTK theme draws.
pub const native_class = "pearl-native";
/// The status colors layers read, which `style.css` defines on the root.
/// With libpearl's widgets off they are all the component provider loads.
pub const native_tokens = ".pearl-root.$scope { --pearl-ok: var(--pearl-success, mix(#2ec27e, var(--pearl-text), 0.3)); --pearl-warn: var(--pearl-warning, mix(#e5a50a, var(--pearl-text), 0.3)); --pearl-ok-container: mix(var(--pearl-ok), var(--pearl-surface), 0.82); --pearl-warn-container: mix(var(--pearl-warn), var(--pearl-surface), 0.82); }\n";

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
    layers: *gtk.CssProvider,
    enabled: std.EnumSet(Layer) = .empty,
    widgets: bool = true,
    scope: [:0]const u8 = "pearl-dark",
    palette: theme.Palette = theme.dark,
    owned: ?std.heap.ArenaAllocator = null,

    pub fn init(display: *gdk.Display) Style {
        const vars = gtk.CssProvider.new();
        gtk.StyleContext.addProviderForDisplay(display, vars.as(gtk.StyleProvider), component_priority);
        const provider = gtk.CssProvider.new();
        gtk.StyleContext.addProviderForDisplay(display, provider.as(gtk.StyleProvider), component_priority);
        const layers = gtk.CssProvider.new();
        gtk.StyleContext.addProviderForDisplay(display, layers.as(gtk.StyleProvider), layer_priority);
        // A provider ignores the desktop's contrast preference unless bound to it; both are GTK 4.20.
        if (gtk.getMajorVersion() > 4 or gtk.getMinorVersion() >= 20) {
            for ([_]*gtk.CssProvider{ provider, layers }) |p|
                _ = gtk.Settings.getForDisplay(display).as(gobject.Object).bindProperty("gtk-interface-contrast", p.as(gobject.Object), "prefers-contrast", .{ .sync_create = true });
        }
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
        var self: Style = .{ .display = display, .provider = provider, .vars = vars, .layers = layers };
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
        const raw = if (self.widgets) @import("resources.zig").styleCss() else native_tokens;
        const sheet = theme.scopedRules(a, raw, self.scope) catch return;
        defer a.free(sheet);
        self.loadVars(vars);
        self.provider.loadFromString(sheet);
        self.reloadLayers();
    }

    fn reloadLayers(self: *Style) void {
        var css: std.ArrayList(u8) = .empty;
        defer css.deinit(a);
        var it = self.enabled.iterator();
        while (it.next()) |layer| {
            const rules = theme.scopedRules(a, @import("resources.zig").layerCss(layer), self.scope) catch return;
            defer a.free(rules);
            css.appendSlice(a, rules) catch return;
        }
        const z = a.dupeSentinel(u8, css.items, 0) catch return;
        defer a.free(z);
        self.layers.loadFromString(z);
    }

    /// Adds a layer's sheet and tags every toplevel this style applies with its class.
    pub fn addLayer(self: *Style, layer: Layer) void {
        if (self.enabled.contains(layer)) return;
        self.enabled.insert(layer);
        self.reloadLayers();
        var windows = Toplevels.init(self);
        while (windows.next()) |widget| widget.addCssClass(layerClass(layer));
    }

    fn loadVars(self: *Style, vars: []const u8) void {
        const z = a.dupeSentinel(u8, vars, 0) catch return;
        defer a.free(z);
        self.vars.loadFromString(z);
    }

    /// Whether libpearl draws GTK's stock widgets. Off, the desktop's GTK
    /// theme draws them; palette variables and layers stay, and applied
    /// windows carry `pearl-native` so layers can leave stock widgets alone.
    pub fn setWidgets(self: *Style, enabled: bool) void {
        if (self.widgets == enabled) return;
        self.widgets = enabled;
        var windows = Toplevels.init(self);
        while (windows.next()) |widget| {
            if (enabled) widget.removeCssClass(native_class) else widget.addCssClass(native_class);
        }
        self.refresh();
    }

    /// Tag a toplevel with the root scope so component selectors match.
    pub fn apply(self: *Style, widget: *gtk.Widget) void {
        widget.addCssClass("pearl-root");
        widget.addCssClass(self.scope);
        if (!self.widgets) widget.addCssClass(native_class);
        var it = self.enabled.iterator();
        while (it.next()) |layer| widget.addCssClass(layerClass(layer));
        widget.as(gobject.Object).setData(applied_key, self);
    }

    /// Undo `apply`, for a window that switches to the desktop's own theme.
    pub fn remove(self: *Style, widget: *gtk.Widget) void {
        if (widget.as(gobject.Object).getData(applied_key) != @as(?*anyopaque, self)) return;
        widget.removeCssClass("pearl-root");
        widget.removeCssClass(self.scope);
        widget.removeCssClass(native_class);
        var it = self.enabled.iterator();
        while (it.next()) |layer| widget.removeCssClass(layerClass(layer));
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
        var windows = Toplevels.init(self);
        while (windows.next()) |widget| {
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
        gtk.StyleContext.removeProviderForDisplay(self.display, self.layers.as(gtk.StyleProvider));
        self.layers.unref();
        if (self.owned) |*arena| arena.deinit();
    }
};

fn layerClass(layer: Layer) [:0]const u8 {
    return switch (layer) {
        inline else => |l| comptime l.class(),
    };
}

/// The toplevels a style applied, each held only while it is the current one.
const Toplevels = struct {
    style: *Style,
    list: *gio.ListModel,
    index: c_uint = 0,
    current: ?*gobject.Object = null,

    fn init(style: *Style) Toplevels {
        return .{ .style = style, .list = gtk.Window.getToplevels() };
    }

    fn next(self: *Toplevels) ?*gtk.Widget {
        if (self.current) |object| object.unref();
        self.current = null;
        while (self.index < self.list.getNItems()) {
            const object: *gobject.Object = @ptrCast(@alignCast(self.list.getItem(self.index) orelse {
                self.index += 1;
                continue;
            }));
            self.index += 1;
            self.current = object;
            const widget = gobject.ext.cast(gtk.Widget, object) orelse {
                object.unref();
                self.current = null;
                continue;
            };
            if (widget.as(gobject.Object).getData(applied_key) == @as(?*anyopaque, self.style)) return widget;
            object.unref();
            self.current = null;
        }
        return null;
    }
};

const Owned = struct { scope: [:0]const u8, palette: theme.Palette };

fn own(allocator: std.mem.Allocator, scope_name: [:0]const u8, palette: theme.Palette) !Owned {
    var copy = palette;
    inline for (@typeInfo(theme.Palette).@"struct".field_names) |field| @field(copy, field) = try allocator.dupe(u8, @field(palette, field));
    return .{ .scope = try allocator.dupeSentinel(u8, scope_name, 0), .palette = copy };
}

test "the native status tokens match the component sheet's" {
    const css = @import("resources.zig").styleCss();
    const first = css[0 .. std.mem.indexOfScalar(u8, css, '\n') orelse css.len];
    var decls = std.mem.splitScalar(u8, native_tokens[std.mem.indexOfScalar(u8, native_tokens, '{').? + 1 .. std.mem.lastIndexOfScalar(u8, native_tokens, '}').?], ';');
    var count: usize = 0;
    while (decls.next()) |decl| {
        const trimmed = std.mem.trim(u8, decl, " ");
        if (trimmed.len == 0) continue;
        try std.testing.expect(std.mem.indexOf(u8, first, trimmed) != null);
        count += 1;
    }
    try std.testing.expectEqual(@as(usize, 4), count);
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
