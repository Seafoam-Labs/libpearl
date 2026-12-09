//! Tier 2-Z core boundary: the only symbols exported from libpearl-1.so.
//! Everything here is `export fn` (C calling convention at the machine level)
//! over the native implementation; the Zig facade (facade.zig) declares these
//! as extern and restores the ergonomic API. Boundary vocabulary: opaque
//! handles, extern structs, slices, sentinel strings, GTK C types, ints/bools.
//! No error unions, optionals-of-struct, comptime or generics cross this line.
//! Lockstep contract: core and consumers share the distro Zig pin.
const std = @import("std");
const gtk = @import("gtk4");
const gdk = @import("gdk4");
const gio = @import("gio2");
const gobject = @import("gobject2");
const root = @import("resources.zig");
const widgets = @import("widgets.zig");
const sm = @import("style_manager.zig");
const theme = @import("libpearl_pure").theme;
const engine = @import("engine/integrations.zig");
const dispatch = @import("engine/dispatch.zig");
const dispatch_impl = @import("engine/dispatch_impl.zig");

/// Engine boundary (decision (a)): the pearl-themes facade dispatches engine
/// operations into this core. Same-process lockstep; pointers cross as ints.
export fn pearl_themes_dispatch(op: [*:0]const u8, input: [*:0]const u8, out: *dispatch.Result) callconv(.c) void {
    _ = engine;
    dispatch_impl.handle(std.mem.span(op), std.mem.span(input), out);
}

const provider = @import("engine/theme_provider.zig");
const generator = @import("engine/generator.zig");
const catalog_mod = @import("engine/catalog.zig");

fn optSlice(ptr: ?[*]const u8, len: usize) ?[]const u8 {
    return if (ptr) |p| p[0..len] else null;
}

export fn pearl_provider_capture(alloc: *const std.mem.Allocator, p: *const provider.Input, dyn: ?[*]const u8, dyn_len: usize, img: ?[*]const u8, img_len: usize, cancel: *gio.Cancellable, scratch: [*:0]const u8, context: *generator.Context, out: *provider.Snapshot) c_int {
    out.* = provider.captureImpl(alloc, p.*, optSlice(dyn, dyn_len), optSlice(img, img_len), cancel, std.mem.span(scratch), context) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_provider_refresh(alloc: *const std.mem.Allocator, result: *provider.Snapshot, p: *const provider.Input, dyn: ?[*]const u8, dyn_len: usize, img: ?[*]const u8, img_len: usize, cancel: *gio.Cancellable, scratch: [*:0]const u8, context: *generator.Context) c_int {
    provider.refreshColorsImpl(alloc, result, p.*, optSlice(dyn, dyn_len), optSlice(img, img_len), cancel, std.mem.span(scratch), context) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_provider_selection_key(alloc: *const std.mem.Allocator, p: *const provider.Input, out: *[]const u8) c_int {
    out.* = provider.selectionKeyImpl(alloc, p.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_provider_catalog(alloc: *const std.mem.Allocator, themes: *const catalog_mod.Catalog, out: *provider.Catalog) c_int {
    out.* = provider.catalogImpl(alloc, themes.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_provider_roots(alloc: *const std.mem.Allocator, out: *[]const [:0]const u8) c_int {
    out.* = provider.rootsImpl(alloc) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}

const a = std.heap.c_allocator;

/// Append-only result codes (meaningful errors). Engine entries (slice 3)
/// return these plus a message out-param; slice 1/2 calls are infallible or
/// report through GTK/GError-free void contracts as today.
pub const PearlResult = enum(c_int) {
    ok = 0,
    invalid_document = 1,
    io = 2,
    integrity = 3,
    catalog_changed = 4,
    profile_corrupt = 5,
    network = 6,
    unsupported = 7,
    conflict = 8,
    cancelled = 9,
};

/// Frozen mirror of theme.Palette (13 roles, order frozen at P0). Roles cross
/// as ptr+len because palette slices may be runtime-allocated (JSON parses).
pub const PearlStr = extern struct { ptr: [*]const u8, len: usize };
pub const PearlPalette = extern struct {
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

fn str(s: PearlStr) []const u8 {
    return s.ptr[0..s.len];
}
fn toPalette(p: PearlPalette) theme.Palette {
    return .{
        .surface = str(p.surface),
        .low = str(p.low),
        .container = str(p.container),
        .high = str(p.high),
        .text = str(p.text),
        .secondary = str(p.secondary),
        .primary = str(p.primary),
        .on_primary = str(p.on_primary),
        .primary_container = str(p.primary_container),
        .on_container = str(p.on_container),
        .outline = str(p.outline),
        .error_color = str(p.error_color),
        .error_container = str(p.error_container),
    };
}

pub const PearlStyle = opaque {
    fn cast(handle: *PearlStyle) *sm.Style {
        return @ptrCast(@alignCast(handle));
    }
};

export fn pearl_abi_version() u32 {
    return 1;
}

export fn pearl_init() void {
    root.init();
}

export fn pearl_scope(widget: *gtk.Widget, classes: [*]const [*:0]const u8, n: usize) void {
    sm.scope(widget, classes[0..n]);
}

/// Component stylesheet bytes: installed Tier 1 data when present, else the
/// embedded bundle. Cached for process lifetime; no free by caller.
export fn pearl_style_css(out_len: *usize) ?[*]const u8 {
    const bytes = root.styleCss();
    out_len.* = bytes.len;
    return bytes.ptr;
}

export fn pearl_style_init(display: *gdk.Display) *PearlStyle {
    const style = a.create(sm.Style) catch unreachable;
    style.* = sm.Style.init(display);
    return @ptrCast(style);
}

export fn pearl_style_provider(handle: *PearlStyle) *gtk.CssProvider {
    return PearlStyle.cast(handle).provider;
}

export fn pearl_style_refresh(handle: *PearlStyle) void {
    PearlStyle.cast(handle).refresh();
}

export fn pearl_style_apply(handle: *PearlStyle, widget: *gtk.Widget) void {
    PearlStyle.cast(handle).apply(widget);
}

export fn pearl_style_set_palette(handle: *PearlStyle, new_scope: [*:0]const u8, palette: PearlPalette) void {
    PearlStyle.cast(handle).setPalette(std.mem.span(new_scope), toPalette(palette));
}

export fn pearl_style_deinit(handle: ?*PearlStyle) void {
    const h = handle orelse return;
    const style = PearlStyle.cast(h);
    style.deinit();
    a.destroy(style);
}

// ---- widgets (slice 2) ----

export fn pearl_readable(text: [*:0]const u8) ?[*:0]const u8 {
    const span = std.mem.span(text);
    const out = widgets.readable(a, span);
    if (out.len == 0 and span.len != 0) return null;
    return out.ptr;
}

export fn pearl_label(text: [*:0]const u8, class: ?[*:0]const u8) *gtk.Label {
    return widgets.label(text, class);
}
export fn pearl_column(spacing: c_int) *gtk.Box {
    return widgets.column(spacing);
}
export fn pearl_row(spacing: c_int) *gtk.Box {
    return widgets.row(spacing);
}
export fn pearl_wrapping_button(text: [*:0]const u8) *gtk.Button {
    return widgets.wrappingButton(text);
}

pub const PearlSessionContent = extern struct { box: *gtk.Box, caption: *gtk.Label };
export fn pearl_session_content(icon_name: [*:0]const u8, text: [*:0]const u8) PearlSessionContent {
    const c = widgets.sessionContent(icon_name, text);
    return .{ .box = c.box, .caption = c.caption };
}
pub const PearlSessionTile = extern struct { button: *gtk.Button, caption: *gtk.Label };
export fn pearl_session_tile(icon_name: [*:0]const u8, text: [*:0]const u8) PearlSessionTile {
    const t = widgets.sessionTile(icon_name, text);
    return .{ .button = t.button, .caption = t.caption };
}
export fn pearl_name(widget: *gtk.Widget, text: [*:0]const u8) void {
    widgets.name(widget, text);
}
export fn pearl_expander(title: ?[*:0]const u8) *gtk.Expander {
    return widgets.expander(title);
}
export fn pearl_tag_expander_arrow(target: *gtk.Expander, css_class: [*:0]const u8) void {
    widgets.tagExpanderArrow(target, css_class);
}
export fn pearl_icon(symbol: [*:0]const u8) *gtk.Image {
    return widgets.icon(symbol);
}
export fn pearl_icon_button(symbol: [*:0]const u8, tooltip: [*:0]const u8) *gtk.Button {
    return widgets.iconButton(symbol, tooltip);
}
pub const PearlMenuItem = extern struct { button: *gtk.Button, label: *gtk.Label };
export fn pearl_menu_item(symbol: ?[*:0]const u8, text: [*:0]const u8) PearlMenuItem {
    const m = widgets.menuItem(symbol, text);
    return .{ .button = m.button, .label = m.label };
}
export fn pearl_card() *gtk.Box {
    return widgets.card();
}
pub const PearlDisclosure = extern struct { expander: *gtk.Expander, heading: *gtk.Box, summary: *gtk.Label };
export fn pearl_disclosure(title: [*:0]const u8, summary: ?[*:0]const u8) PearlDisclosure {
    const d = widgets.disclosure(title, summary);
    return .{ .expander = d.expander, .heading = d.heading, .summary = d.summary };
}
export fn pearl_append_stacked(host: *gtk.Box, child: *gtk.Widget) void {
    widgets.appendStacked(host, child);
}
export fn pearl_disclosure_stack(host: *gtk.Box) *gtk.Box {
    return widgets.disclosureStack(host);
}
/// Runtime maximum; the facade keeps a comptime wrapper over this.
export fn pearl_clamp(maximum: c_int, child: *gtk.Widget) *gtk.Widget {
    return widgets.clampRuntime(maximum, child);
}
export fn pearl_action_flow(maximum: c_uint) *gtk.FlowBox {
    return widgets.actionFlow(maximum);
}
export fn pearl_form_row(host: *gtk.Box, title: [*:0]const u8, description: ?[*:0]const u8, control: *gtk.Widget) void {
    widgets.formRow(host, std.mem.span(title), if (description) |d| std.mem.span(d) else null, control);
}
export fn pearl_form_line(host: *gtk.Box, title: [*:0]const u8, description: ?[*:0]const u8, control: *gtk.Widget) *gtk.FlowBox {
    return widgets.formLine(host, std.mem.span(title), if (description) |d| std.mem.span(d) else null, control);
}
export fn pearl_describe_row(control: *gtk.Widget, description: [*:0]const u8) void {
    widgets.describeRow(control, std.mem.span(description));
}
export fn pearl_row_description(control: *gtk.Widget) *gtk.Label {
    return widgets.rowDescription(control);
}
export fn pearl_flow(maximum: c_uint) *gtk.FlowBox {
    return widgets.flow(maximum);
}
export fn pearl_section(title: *gtk.Label, detail: ?*gtk.Label, trailing: *gtk.Widget) *gtk.Box {
    return widgets.section(title, detail, trailing);
}
pub const PearlTile = extern struct { button: *gtk.ToggleButton, subtitle: *gtk.Label };
export fn pearl_tile(symbol: [*:0]const u8, title: *gtk.Label, subtitle: *gtk.Label, active: bool) PearlTile {
    const t = widgets.tile(symbol, title, subtitle, active);
    return .{ .button = t.button, .subtitle = t.subtitle };
}
export fn pearl_pill(text: [*:0]const u8, active: bool) *gtk.ToggleButton {
    return widgets.pill(text, active);
}
pub const PearlSlider = extern struct { box: *gtk.Box, scale: *gtk.Scale, symbol: *gtk.Image };
export fn pearl_slider(title: *gtk.Label, symbol: [*:0]const u8, value: f64) PearlSlider {
    const s = widgets.slider(title, symbol, value);
    return .{ .box = s.box, .scale = s.scale, .symbol = s.symbol };
}
export fn pearl_volume_symbol(muted: bool, percent: u8) [*:0]const u8 {
    return widgets.volumeSymbol(muted, percent);
}
export fn pearl_back_icon(rtl: bool) [*:0]const u8 {
    return widgets.backIcon(rtl);
}
export fn pearl_forward_icon(rtl: bool) [*:0]const u8 {
    return widgets.forwardIcon(rtl);
}
export fn pearl_status(kind: c_int, title: *gtk.Label, detail: *gtk.Label) *gtk.Box {
    return widgets.status(@fromBackingInt(@intCast(kind)), title, detail);
}
export fn pearl_list_setup(factory: *gtk.SignalListItemFactory, object: *gobject.Object, data: ?*anyopaque) callconv(.c) void {
    widgets.listSetup(factory, object, data);
}
export fn pearl_list_bind(factory: *gtk.SignalListItemFactory, object: *gobject.Object, data: ?*anyopaque) callconv(.c) void {
    widgets.listBind(factory, object, data);
}
