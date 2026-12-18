//! libpearl facade (Tier 2-Z): the module consumers import. Extern declarations
//! over the prebuilt core (libpearl-1.so) plus thin wrappers restoring the
//! ergonomic source-level API, and source re-exports of the pure/comptime
//! parts that never cross the boundary. Lockstep: core and consumers share
//! the distro Zig pin; layout drift fails the assertions below, not users.
const std = @import("std");
const gtk = @import("gtk4");
const gdk = @import("gdk4");
const gobject = @import("gobject2");

extern fn g_free(mem: ?*anyopaque) void;

// ---- pure / comptime parts: source, unchanged ----
pub const util = @import("libpearl_pure").util;
pub const safe_text = @import("libpearl_pure").safe_text;
pub const theme = @import("libpearl_pure").theme;
pub const style = @import("libpearl_pure").style;
pub const palette_model = @import("libpearl_pure").palette_model;
pub const palette_resolver = @import("libpearl_pure").palette_resolver;
pub const render_data = @import("libpearl_pure").render_data;
pub const package_model = @import("libpearl_pure").package_model;
pub const terminal_colors = @import("libpearl_pure").terminal_colors;
pub const asset_model = @import("libpearl_pure").asset_model;
pub const progress = @import("libpearl_pure").progress;
pub const selection = @import("libpearl_pure").selection;
pub const wire = @import("libpearl_pure").wire;
pub const appearance = @import("libpearl_pure").appearance;

// ---- boundary mirrors (layouts frozen at P0, asserted below) ----
const PearlStr = extern struct { ptr: [*]const u8, len: usize };
const PearlPalette = extern struct {
    surface: PearlStr,
    low: PearlStr,
    container: PearlStr,
    high: PearlStr,
    text: PearlStr,
    secondary: PearlStr,
    primary: PearlStr,
    on_primary: PearlStr,
    primary_container: PearlStr,
    on_container: PearlStr,
    outline: PearlStr,
    error_color: PearlStr,
    error_container: PearlStr,
};
const PearlSessionContent = extern struct { box: *gtk.Box, caption: *gtk.Label };
const PearlSessionTile = extern struct { button: *gtk.Button, caption: *gtk.Label };
const PearlMenuItem = extern struct { button: *gtk.Button, label: *gtk.Label };
const PearlDisclosure = extern struct { expander: *gtk.Expander, heading: *gtk.Box, summary: *gtk.Label };
const PearlTile = extern struct { button: *gtk.ToggleButton, subtitle: *gtk.Label };
const PearlSlider = extern struct { box: *gtk.Box, scale: *gtk.Scale, symbol: *gtk.Image };
const PearlStyle = opaque {};

extern fn pearl_abi_version() u32;
extern fn pearl_init() void;
extern fn pearl_scope(widget: *gtk.Widget, classes: [*]const [*:0]const u8, n: usize) void;
extern fn pearl_style_css(out_len: *usize) ?[*]const u8;
extern fn pearl_style_init(display: *gdk.Display) *PearlStyle;
extern fn pearl_style_provider(handle: *PearlStyle) *gtk.CssProvider;
extern fn pearl_style_refresh(handle: *PearlStyle) void;
extern fn pearl_style_apply(handle: *PearlStyle, widget: *gtk.Widget) void;
extern fn pearl_style_remove(handle: *PearlStyle, widget: *gtk.Widget) void;
extern fn pearl_style_add_layer(handle: *PearlStyle, layer: c_int) void;
extern fn pearl_style_set_widgets(handle: *PearlStyle, enabled: c_int) void;
extern fn pearl_style_set_palette(handle: *PearlStyle, new_scope: [*:0]const u8, palette: PearlPalette) void;
extern fn pearl_style_deinit(handle: ?*PearlStyle) void;
extern fn pearl_readable(text: [*:0]const u8) ?[*:0]u8;
extern fn pearl_label(text: [*:0]const u8, class: ?[*:0]const u8) *gtk.Label;
extern fn pearl_column(spacing: c_int) *gtk.Box;
extern fn pearl_row(spacing: c_int) *gtk.Box;
extern fn pearl_wrapping_button(text: [*:0]const u8) *gtk.Button;
extern fn pearl_session_content(icon_name: [*:0]const u8, text: [*:0]const u8) PearlSessionContent;
extern fn pearl_session_tile(icon_name: [*:0]const u8, text: [*:0]const u8) PearlSessionTile;
extern fn pearl_name(widget: *gtk.Widget, text: [*:0]const u8) void;
extern fn pearl_expander(title: ?[*:0]const u8) *gtk.Expander;
extern fn pearl_tag_expander_arrow(target: *gtk.Expander, css_class: [*:0]const u8) void;
extern fn pearl_icon(symbol: [*:0]const u8) *gtk.Image;
extern fn pearl_icon_button(symbol: [*:0]const u8, tooltip: [*:0]const u8) *gtk.Button;
extern fn pearl_menu_item(symbol: ?[*:0]const u8, text: [*:0]const u8) PearlMenuItem;
extern fn pearl_card() *gtk.Box;
extern fn pearl_disclosure(title: [*:0]const u8, summary: ?[*:0]const u8) PearlDisclosure;
extern fn pearl_append_stacked(host: *gtk.Box, child: *gtk.Widget) void;
extern fn pearl_disclosure_stack(host: *gtk.Box) *gtk.Box;
extern fn pearl_clamp(maximum: c_int, child: *gtk.Widget) *gtk.Widget;
extern fn pearl_action_flow(maximum: c_uint) *gtk.FlowBox;
extern fn pearl_form_row(host: *gtk.Box, title: [*:0]const u8, description: ?[*:0]const u8, control: *gtk.Widget) void;
extern fn pearl_form_line(host: *gtk.Box, title: [*:0]const u8, description: ?[*:0]const u8, control: *gtk.Widget) *gtk.FlowBox;
extern fn pearl_describe_row(control: *gtk.Widget, description: [*:0]const u8) void;
extern fn pearl_row_description(control: *gtk.Widget) *gtk.Label;
extern fn pearl_flow(maximum: c_uint) *gtk.FlowBox;
extern fn pearl_section(title: *gtk.Label, detail: ?*gtk.Label, trailing: *gtk.Widget) *gtk.Box;
extern fn pearl_tile(symbol: [*:0]const u8, title: *gtk.Label, subtitle: *gtk.Label, active: bool) PearlTile;
extern fn pearl_pill(text: [*:0]const u8, active: bool) *gtk.ToggleButton;
extern fn pearl_slider(title: *gtk.Label, symbol: [*:0]const u8, value: f64) PearlSlider;
extern fn pearl_volume_symbol(muted: bool, percent: u8) [*:0]const u8;
extern fn pearl_back_icon(rtl: bool) [*:0]const u8;
extern fn pearl_forward_icon(rtl: bool) [*:0]const u8;
extern fn pearl_status(kind: c_int, title: *gtk.Label, detail: *gtk.Label) *gtk.Box;
extern fn pearl_list_setup(factory: *gtk.SignalListItemFactory, object: *gobject.Object, data: ?*anyopaque) callconv(.c) void;
extern fn pearl_list_bind(factory: *gtk.SignalListItemFactory, object: *gobject.Object, data: ?*anyopaque) callconv(.c) void;

pub fn init() void {
    pearl_init();
}

pub fn scope(widget: *gtk.Widget, classes: []const [:0]const u8) void {
    // [:0]const u8 is a fat slice; the boundary takes thin sentinel pointers.
    var buf: [32][*:0]const u8 = undefined;
    if (classes.len <= buf.len) {
        for (classes, 0..) |c, i| buf[i] = c.ptr;
        pearl_scope(widget, &buf, classes.len);
        return;
    }
    const alloc = std.heap.c_allocator;
    const tmp = alloc.alloc([*:0]const u8, classes.len) catch return;
    defer alloc.free(tmp);
    for (classes, 0..) |c, i| tmp[i] = c.ptr;
    pearl_scope(widget, tmp.ptr, classes.len);
}

/// Component stylesheet bytes (Tier 1 installed file or embedded bundle).
/// Valid for process lifetime; do not free.
pub fn styleCss() []const u8 {
    var n: usize = 0;
    const ptr = pearl_style_css(&n) orelse return "";
    return ptr[0..n];
}

fn toPalette(p: theme.Palette) PearlPalette {
    const s = struct {
        fn f(v: []const u8) PearlStr {
            return .{ .ptr = v.ptr, .len = v.len };
        }
    }.f;
    return .{
        .surface = s(p.surface),
        .low = s(p.low),
        .container = s(p.container),
        .high = s(p.high),
        .text = s(p.text),
        .secondary = s(p.secondary),
        .primary = s(p.primary),
        .on_primary = s(p.on_primary),
        .primary_container = s(p.primary_container),
        .on_container = s(p.on_container),
        .outline = s(p.outline),
        .error_color = s(p.error_color),
        .error_container = s(p.error_container),
    };
}

pub const Style = struct {
    display: *gdk.Display,
    provider: *gtk.CssProvider,
    scope: [:0]const u8 = "pearl-dark",
    palette: theme.Palette = theme.dark,
    handle: *PearlStyle,

    pub fn init(display: *gdk.Display) Style {
        const handle = pearl_style_init(display);
        return .{ .display = display, .provider = pearl_style_provider(handle), .handle = handle };
    }
    pub fn refresh(self: *Style) void {
        pearl_style_refresh(self.handle);
    }
    pub fn apply(self: *Style, widget: *gtk.Widget) void {
        pearl_style_apply(self.handle, widget);
    }
    pub fn remove(self: *Style, widget: *gtk.Widget) void {
        pearl_style_remove(self.handle, widget);
    }
    pub fn addLayer(self: *Style, layer: theme.Layer) void {
        pearl_style_add_layer(self.handle, @backingInt(layer));
    }
    pub fn setWidgets(self: *Style, enabled: bool) void {
        pearl_style_set_widgets(self.handle, @intFromBool(enabled));
    }
    pub fn setPalette(self: *Style, new_scope: [:0]const u8, palette: theme.Palette) void {
        self.scope = new_scope;
        self.palette = palette;
        pearl_style_set_palette(self.handle, new_scope, toPalette(palette));
    }
    pub fn deinit(self: *Style) void {
        pearl_style_deinit(self.handle);
    }
};

pub const widgets = struct {
    pub fn readable(alloc: std.mem.Allocator, text: []const u8) [:0]const u8 {
        const z = alloc.dupeSentinel(u8, text, 0) catch return "";
        defer alloc.free(z);
        const ptr = pearl_readable(z) orelse return "";
        defer g_free(@constCast(ptr));
        return alloc.dupeSentinel(u8, std.mem.span(ptr), 0) catch return "";
    }
    pub fn label(text: [*:0]const u8, class: ?[*:0]const u8) *gtk.Label {
        return pearl_label(text, class);
    }
    pub fn column(spacing: c_int) *gtk.Box {
        return pearl_column(spacing);
    }
    pub fn row(spacing: c_int) *gtk.Box {
        return pearl_row(spacing);
    }
    pub fn wrappingButton(text: [*:0]const u8) *gtk.Button {
        return pearl_wrapping_button(text);
    }
    pub const SessionTile = struct { button: *gtk.Button, caption: *gtk.Label };
    pub const SessionContent = struct { box: *gtk.Box, caption: *gtk.Label };
    pub fn sessionContent(icon_name: [*:0]const u8, text: [*:0]const u8) SessionContent {
        const c = pearl_session_content(icon_name, text);
        return .{ .box = c.box, .caption = c.caption };
    }
    pub fn sessionTile(icon_name: [*:0]const u8, text: [*:0]const u8) SessionTile {
        const t = pearl_session_tile(icon_name, text);
        return .{ .button = t.button, .caption = t.caption };
    }
    pub fn name(widget: *gtk.Widget, text: [*:0]const u8) void {
        pearl_name(widget, text);
    }
    pub fn expander(title: ?[*:0]const u8) *gtk.Expander {
        return pearl_expander(title);
    }
    pub fn tagExpanderArrow(target: *gtk.Expander, css_class: [*:0]const u8) void {
        pearl_tag_expander_arrow(target, css_class);
    }
    pub fn icon(symbol: [*:0]const u8) *gtk.Image {
        return pearl_icon(symbol);
    }
    pub fn iconButton(symbol: [*:0]const u8, tooltip: [*:0]const u8) *gtk.Button {
        return pearl_icon_button(symbol, tooltip);
    }
    pub const MenuItem = struct { button: *gtk.Button, label: *gtk.Label };
    pub fn menuItem(symbol: ?[*:0]const u8, text: [*:0]const u8) MenuItem {
        const m = pearl_menu_item(symbol, text);
        return .{ .button = m.button, .label = m.label };
    }
    pub fn card() *gtk.Box {
        return pearl_card();
    }
    pub const Disclosure = struct { expander: *gtk.Expander, heading: *gtk.Box, summary: *gtk.Label };
    pub fn disclosure(title: [*:0]const u8, summary: ?[*:0]const u8) Disclosure {
        const d = pearl_disclosure(title, summary);
        return .{ .expander = d.expander, .heading = d.heading, .summary = d.summary };
    }
    pub fn appendStacked(host: *gtk.Box, child: *gtk.Widget) void {
        pearl_append_stacked(host, child);
    }
    pub fn disclosureStack(host: *gtk.Box) *gtk.Box {
        return pearl_disclosure_stack(host);
    }
    pub fn clamp(comptime maximum: c_int, child: *gtk.Widget) *gtk.Widget {
        return pearl_clamp(maximum, child);
    }
    pub fn actionFlow(maximum: c_uint) *gtk.FlowBox {
        return pearl_action_flow(maximum);
    }
    pub fn formRow(host: *gtk.Box, title: [:0]const u8, description: ?[:0]const u8, control: *gtk.Widget) void {
        pearl_form_row(host, title, if (description) |d| d.ptr else null, control);
    }
    pub fn formLine(host: *gtk.Box, title: [:0]const u8, description: ?[:0]const u8, control: *gtk.Widget) *gtk.FlowBox {
        return pearl_form_line(host, title, if (description) |d| d.ptr else null, control);
    }
    pub fn describeRow(control: *gtk.Widget, description: [:0]const u8) void {
        pearl_describe_row(control, description);
    }
    pub fn rowDescription(control: *gtk.Widget) *gtk.Label {
        return pearl_row_description(control);
    }
    pub fn flow(maximum: c_uint) *gtk.FlowBox {
        return pearl_flow(maximum);
    }
    pub fn section(title: *gtk.Label, detail: ?*gtk.Label, trailing: *gtk.Widget) *gtk.Box {
        return pearl_section(title, detail, trailing);
    }
    pub const Tile = struct { button: *gtk.ToggleButton, subtitle: *gtk.Label };
    pub fn tile(symbol: [*:0]const u8, title: *gtk.Label, subtitle: *gtk.Label, active: bool) Tile {
        const t = pearl_tile(symbol, title, subtitle, active);
        return .{ .button = t.button, .subtitle = t.subtitle };
    }
    pub fn pill(text: [*:0]const u8, active: bool) *gtk.ToggleButton {
        return pearl_pill(text, active);
    }
    pub fn slider(title: *gtk.Label, symbol: [*:0]const u8, value: f64) struct { box: *gtk.Box, scale: *gtk.Scale, symbol: *gtk.Image } {
        const s = pearl_slider(title, symbol, value);
        return .{ .box = s.box, .scale = s.scale, .symbol = s.symbol };
    }
    pub fn volumeSymbol(muted: bool, percent: u8) [*:0]const u8 {
        return pearl_volume_symbol(muted, percent);
    }
    pub fn backIcon(rtl: bool) [*:0]const u8 {
        return pearl_back_icon(rtl);
    }
    pub fn forwardIcon(rtl: bool) [*:0]const u8 {
        return pearl_forward_icon(rtl);
    }
    pub const Status = enum { empty, failure, pending };
    pub fn status(kind: Status, title: *gtk.Label, detail: *gtk.Label) *gtk.Box {
        return pearl_status(@backingInt(kind), title, detail);
    }
    pub const listSetup = pearl_list_setup;
    pub const listBind = pearl_list_bind;
};

test "boundary layouts are frozen" {
    try std.testing.expectEqual(@as(usize, 13 * @sizeOf(PearlStr)), @sizeOf(PearlPalette));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(PearlPalette, "surface"));
    try std.testing.expectEqual(@as(usize, 12 * @sizeOf(PearlStr)), @offsetOf(PearlPalette, "error_container"));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(PearlTile, "button"));
    try std.testing.expectEqual(@sizeOf(*gtk.Label), @offsetOf(PearlTile, "subtitle"));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(PearlDisclosure, "expander"));
    try std.testing.expectEqual(@sizeOf(*gtk.Expander), @offsetOf(PearlDisclosure, "heading"));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(PearlSlider, "box"));
    try std.testing.expectEqual(@sizeOf(*gtk.Box), @offsetOf(PearlSlider, "scale"));
    try std.testing.expectEqual(2 * @sizeOf(*gtk.Box), @offsetOf(PearlSlider, "symbol"));
}

test "facade readable matches source semantics" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("Reverse dwindle", widgets.readable(a, "reverse-dwindle"));
    try std.testing.expectEqualStrings("Wi-Fi", widgets.readable(a, "Wi-Fi"));
}

test "abi version matches facade expectation" {
    try std.testing.expectEqual(@as(u32, 1), pearl_abi_version());
}

test "tier 1 installed stylesheet overrides the bundle" {
    const alloc = std.testing.allocator;
    const dir = try std.fmt.allocPrintSentinel(alloc, "/tmp/pearl-facade-tier1-{d}", .{std.c.getpid()}, 0);
    defer alloc.free(dir);
    _ = mkdir(dir, 0o755);
    const path = try std.fs.path.join(alloc, &.{ dir, "style.css" });
    defer alloc.free(path);
    const zp = try alloc.dupeSentinel(u8, path, 0);
    defer alloc.free(zp);
    const marker = "/* tier1 override marker */\n";
    try std.testing.expect(g_file_set_contents(zp, marker.ptr, @intCast(marker.len), null) != 0);
    const version_path = try std.fmt.allocPrintSentinel(alloc, "{s}/version", .{dir}, 0);
    defer alloc.free(version_path);
    const version = @import("libpearl_version").string;
    try std.testing.expect(g_file_set_contents(version_path, version.ptr, @intCast(version.len), null) != 0);
    try std.testing.expect(setenv("PEARL_LIBPEARL_DATA", dir, 1) == 0);
    try std.testing.expectEqualStrings(marker, styleCss());
    _ = unlink(zp);
    _ = unlink(version_path);
    _ = rmdir(dir);
}

extern fn g_file_set_contents(filename: [*:0]const u8, contents: [*]const u8, length: isize, err: ?*anyopaque) c_int;
extern fn setenv(name: [*:0]const u8, value: [*:0]const u8, overwrite: c_int) c_int;
extern fn mkdir(path: [*:0]const u8, mode: c_uint) c_int;
extern fn unlink(path: [*:0]const u8) c_int;
extern fn rmdir(path: [*:0]const u8) c_int;
