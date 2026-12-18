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
const assets_mod = @import("engine/assets.zig");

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

export fn pearl_style_remove(handle: *PearlStyle, widget: *gtk.Widget) void {
    PearlStyle.cast(handle).remove(widget);
}

export fn pearl_style_add_layer(handle: *PearlStyle, layer: c_int) void {
    PearlStyle.cast(handle).addLayer(std.enums.fromInt(sm.Layer, layer) orelse return);
}

export fn pearl_style_set_widgets(handle: *PearlStyle, enabled: c_int) void {
    PearlStyle.cast(handle).setWidgets(enabled != 0);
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

const snapshots_mod = @import("engine/snapshots.zig");
const publishing_mod = @import("engine/publishing.zig");
const palette_runtime_mod = @import("engine/palette_runtime.zig");
const asset_store_mod = @import("engine/asset_store.zig");
const package_mod = @import("engine/package.zig");

export fn pearl_catalog_roots(alloc: *const std.mem.Allocator, out: *[]const [:0]const u8) c_int {
    out.* = catalog_mod.rootsImpl(alloc.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_catalog_scan(alloc: *const std.mem.Allocator, out: *catalog_mod.Catalog) c_int {
    out.* = catalog_mod.scanImpl(alloc.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_snapshots_write(alloc: *const std.mem.Allocator, directory: [*:0]const u8, digest_ptr: [*]const u8, digest_len: usize, bytes_ptr: [*]const u8, bytes_len: usize) c_int {
    snapshots_mod.writeImpl(alloc.*, std.mem.span(directory), digest_ptr[0..digest_len], bytes_ptr[0..bytes_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_snapshots_prune(alloc: *const std.mem.Allocator, directory: [*:0]const u8, current_ptr: [*]const u8, current_len: usize, previous_ptr: [*]const u8, previous_len: usize) c_int {
    snapshots_mod.pruneImpl(alloc.*, std.mem.span(directory), current_ptr[0..current_len], previous_ptr[0..previous_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_publishing_build(alloc: *const std.mem.Allocator, path: [*:0]const u8, output: [*:0]const u8, cancel: *gio.Cancellable, out: *[]const u8) c_int {
    out.* = publishing_mod.buildImpl(alloc.*, std.mem.span(path), std.mem.span(output), cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_palette_runtime_load(alloc: *const std.mem.Allocator, dir_ptr: [*]const u8, dir_len: usize, p: *const @import("libpearl_pure").selection.Theme, out: *?palette_runtime_mod.Record) c_int {
    out.* = palette_runtime_mod.loadImpl(alloc.*, dir_ptr[0..dir_len], p.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_palette_runtime_save(alloc: *const std.mem.Allocator, dir_ptr: [*]const u8, dir_len: usize, p: *const @import("libpearl_pure").selection.Theme, source: *const @import("libpearl_pure").palette_model.Source, custom: *const @import("engine/resolve.zig").Resolved) c_int {
    palette_runtime_mod.saveImpl(alloc.*, dir_ptr[0..dir_len], p.*, source.*, custom.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_asset_store_save(alloc: *const std.mem.Allocator, root_z: [*:0]const u8, blobs_ptr: [*]const assets_mod.Blob, blobs_len: usize) c_int {
    asset_store_mod.saveImpl(alloc.*, std.mem.span(root_z), blobs_ptr[0..blobs_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_asset_store_load(alloc: *const std.mem.Allocator, root_z: [*:0]const u8, images_ptr: [*]const assets_mod.Image, images_len: usize, out: *[]const assets_mod.Blob) c_int {
    out.* = asset_store_mod.loadImpl(alloc.*, std.mem.span(root_z), images_ptr[0..images_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_asset_store_prune(alloc: *const std.mem.Allocator, root_z: [*:0]const u8, snapshots: [*:0]const u8) c_int {
    asset_store_mod.pruneImpl(alloc.*, std.mem.span(root_z), std.mem.span(snapshots)) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_package_read(alloc: *const std.mem.Allocator, base: c_int, path_ptr: [*]const u8, path_len: usize, limit: usize, out: *[]u8) c_int {
    out.* = package_mod.readImpl(alloc.*, base, path_ptr[0..path_len], limit) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_package_remaining(alloc: *const std.mem.Allocator, path: [*:0]const u8, out: *[]const package_mod.File) c_int {
    out.* = package_mod.remainingImpl(alloc.*, std.mem.span(path)) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_package_load(alloc: *const std.mem.Allocator, path: [*:0]const u8, out: *package_mod.Package) c_int {
    out.* = package_mod.loadImpl(alloc.*, std.mem.span(path)) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}

const ap_mod = @import("engine/application_profiles.zig");
const profiles_mod = @import("engine/matugen_profiles.zig");

export fn pearl_ap_save_runtime(alloc: *const std.mem.Allocator, root_ptr: [*]const u8, root_len: usize, p: *const ap_mod.Input, snapshot: *const provider.Snapshot) c_int {
    ap_mod.saveRuntimeImpl(alloc.*, root_ptr[0..root_len], p.*, snapshot.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_load_runtime(alloc: *const std.mem.Allocator, root_ptr: [*]const u8, root_len: usize, p: *const ap_mod.Input, out: *?provider.Snapshot) c_int {
    out.* = ap_mod.loadRuntimeImpl(alloc.*, root_ptr[0..root_len], p.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_save(alloc: *const std.mem.Allocator, root_ptr: [*]const u8, root_len: usize, snapshot: *const provider.Snapshot, out: *[]const u8) c_int {
    out.* = ap_mod.saveImpl(alloc.*, root_ptr[0..root_len], snapshot.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_load(alloc: *const std.mem.Allocator, root_ptr: [*]const u8, root_len: usize, digest_ptr: [*]const u8, digest_len: usize, out: *provider.Snapshot) c_int {
    out.* = ap_mod.loadImpl(alloc.*, root_ptr[0..root_len], digest_ptr[0..digest_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_prune(alloc: *const std.mem.Allocator, root_ptr: [*]const u8, root_len: usize, retained_ptr: [*]const []const u8, retained_len: usize) c_int {
    ap_mod.pruneImpl(alloc.*, root_ptr[0..root_len], retained_ptr[0..retained_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_render(alloc: *const std.mem.Allocator, captured: *const provider.Captured, snapshot: *const provider.Snapshot, scratch_root: [*:0]const u8, cancel: *gio.Cancellable, out: *[]const ap_mod.Output) c_int {
    out.* = ap_mod.renderImpl(alloc.*, captured.*, snapshot.*, std.mem.span(scratch_root), cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_render_with_context(alloc: *const std.mem.Allocator, captured: *const provider.Captured, snapshot: *const provider.Snapshot, scratch_root: [*:0]const u8, cancel: *gio.Cancellable, context: *generator.Context, out: *[]const ap_mod.Output) c_int {
    out.* = ap_mod.renderWithContextImpl(alloc.*, captured.*, snapshot.*, std.mem.span(scratch_root), cancel, context) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_review_starship(alloc: *const std.mem.Allocator, config_ptr: [*]const u8, config_len: usize, snapshot: *const provider.Snapshot, cancel: *gio.Cancellable, out: *ap_mod.Review) c_int {
    out.* = ap_mod.reviewStarshipImpl(alloc.*, config_ptr[0..config_len], snapshot.*, cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_install_starship(alloc: *const std.mem.Allocator, config_ptr: [*]const u8, config_len: usize, snapshot: *const provider.Snapshot, expected_ptr: [*]const u8, expected_len: usize, cancel: *gio.Cancellable) c_int {
    ap_mod.installStarshipImpl(alloc.*, config_ptr[0..config_len], snapshot.*, expected_ptr[0..expected_len], cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_install_starship_guarded(alloc: *const std.mem.Allocator, config_ptr: [*]const u8, config_len: usize, snapshot: *const provider.Snapshot, expected_ptr: [*]const u8, expected_len: usize, cancel: *gio.Cancellable, guard: *const @import("engine/publication.zig").Guard) c_int {
    ap_mod.installStarshipGuardedImpl(alloc.*, config_ptr[0..config_len], snapshot.*, expected_ptr[0..expected_len], cancel, guard.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_reconcile(alloc: *const std.mem.Allocator, config_ptr: [*]const u8, config_len: usize, enabled: bool, snapshot: *const provider.Snapshot, cancel: *gio.Cancellable, out: *profiles_mod.Status) c_int {
    out.* = ap_mod.reconcileImpl(alloc.*, config_ptr[0..config_len], enabled, snapshot.*, cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_reconcile_guarded(alloc: *const std.mem.Allocator, config_ptr: [*]const u8, config_len: usize, enabled: bool, snapshot: *const provider.Snapshot, cancel: *gio.Cancellable, context: *generator.Context, guard: *const @import("engine/publication.zig").Guard, out: *profiles_mod.Status) c_int {
    out.* = ap_mod.reconcileGuardedImpl(alloc.*, config_ptr[0..config_len], enabled, snapshot.*, cancel, context, guard.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_ap_verify_package(alloc: *const std.mem.Allocator, path: [*:0]const u8, outdir_ptr: [*]const u8, outdir_len: usize, cancel: *gio.Cancellable, out: *[]const u8) c_int {
    out.* = ap_mod.verifyPackageImpl(alloc.*, std.mem.span(path), outdir_ptr[0..outdir_len], cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}

const repository_mod = @import("engine/repository.zig");
const github_mod = @import("engine/github.zig");
const install_mod = @import("engine/install.zig");
const resolve_mod = @import("engine/resolve.zig");
const palette_file_mod = @import("engine/palette_file.zig");
const archive_writer_mod = @import("engine/archive_writer.zig");

export fn pearl_assets_validate(alloc: *const std.mem.Allocator, id_ptr: [*]const u8, id_len: usize, bytes_ptr: [*]const u8, bytes_len: usize, out: *assets_mod.Validated) c_int {
    out.* = assets_mod.validateImpl(alloc.*, id_ptr[0..id_len], bytes_ptr[0..bytes_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_assets_resource_bytes(alloc: *const std.mem.Allocator, blob: *const assets_mod.Blob, out: *[]u8) c_int {
    out.* = assets_mod.resourceBytesImpl(alloc.*, blob.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_repository_sources(alloc: *const std.mem.Allocator, out: *repository_mod.Sources) c_int {
    out.* = repository_mod.sourcesImpl(alloc.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_repository_save_sources(alloc: *const std.mem.Allocator, value: *const repository_mod.Sources) c_int {
    repository_mod.saveSourcesImpl(alloc.*, value.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_repository_download(alloc: *const std.mem.Allocator, address_ptr: [*]const u8, address_len: usize, max: usize, cancel: *gio.Cancellable, report: ?*@import("libpearl_pure").progress.Progress, out: *[]const u8) c_int {
    out.* = repository_mod.downloadImpl(alloc.*, address_ptr[0..address_len], max, cancel, report) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_repository_refresh(alloc: *const std.mem.Allocator, source: *const repository_mod.Source, address_ptr: [*]const u8, address_len: usize, cancel: *gio.Cancellable, report: ?*@import("libpearl_pure").progress.Progress, out: *repository_mod.Page) c_int {
    out.* = repository_mod.refreshImpl(alloc.*, source.*, address_ptr[0..address_len], cancel, report) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_github_index(alloc: *const std.mem.Allocator, source: *const repository_mod.Source, address_ptr: [*]const u8, address_len: usize, cancel: *gio.Cancellable, out: *repository_mod.Index) c_int {
    out.* = github_mod.indexImpl(alloc.*, source.*, address_ptr[0..address_len], cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_github_load(alloc: *const std.mem.Allocator, release: *const repository_mod.Release, cancel: *gio.Cancellable, progress: ?*@import("libpearl_pure").progress.Progress, out: *package_mod.Package) c_int {
    out.* = github_mod.loadImpl(alloc.*, release.*, cancel, progress) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_install_read_files(alloc: *const std.mem.Allocator, bytes_ptr: [*]const u8, bytes_len: usize, cancel: ?*gio.Cancellable, out: *[]const package_mod.File) c_int {
    out.* = install_mod.readFilesImpl(alloc.*, bytes_ptr[0..bytes_len], cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_install_remove_tree(alloc: *const std.mem.Allocator, path: [*:0]const u8) c_int {
    install_mod.removeTreeImpl(alloc.*, std.mem.span(path)) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_resolve_resolve(alloc: *const std.mem.Allocator, p: *const @import("libpearl_pure").selection.Theme, c: *const catalog_mod.Catalog, check_revision: bool, out: *resolve_mod.Resolved) c_int {
    out.* = resolve_mod.resolveImpl(alloc.*, p.*, c.*, check_revision) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_palette_file_load(alloc: *const std.mem.Allocator, path: [*:0]const u8, cancel: ?*gio.Cancellable, diagnostic: *@import("libpearl_pure").palette_model.Diagnostic, out: *palette_file_mod.File) c_int {
    out.* = palette_file_mod.loadImpl(alloc.*, std.mem.span(path), cancel, diagnostic) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_palette_file_inspect(alloc: *const std.mem.Allocator, path: [*:0]const u8, cancel: ?*gio.Cancellable, diagnostic: *@import("libpearl_pure").palette_model.Diagnostic, out: *palette_file_mod.File) c_int {
    out.* = palette_file_mod.inspectImpl(alloc.*, std.mem.span(path), cancel, diagnostic) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_palette_file_write(alloc: *const std.mem.Allocator, name_ptr: [*]const u8, name_len: usize, bytes_ptr: [*]const u8, bytes_len: usize, expected_ptr: [*]const u8, expected_len: usize, cancel: *gio.Cancellable, diagnostic: *@import("libpearl_pure").palette_model.Diagnostic, out: *palette_file_mod.File) c_int {
    out.* = palette_file_mod.writeImpl(alloc.*, name_ptr[0..name_len], bytes_ptr[0..bytes_len], expected_ptr[0..expected_len], cancel, diagnostic) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_palette_file_export_package(alloc: *const std.mem.Allocator, file: *const palette_file_mod.File, output: [*:0]const u8, publication: *const @import("libpearl_pure").palette_model.Publication, out: *package_mod.Package) c_int {
    out.* = palette_file_mod.exportPackageImpl(alloc.*, file.*, std.mem.span(output), publication.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_archive_writer_pack(alloc: *const std.mem.Allocator, files_ptr: [*]const package_mod.File, files_len: usize, out: *[]const u8) c_int {
    out.* = archive_writer_mod.packImpl(alloc.*, files_ptr[0..files_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}

const discovery_mod = @import("engine/discovery.zig");
const publication_mod = @import("engine/publication.zig");

export fn pearl_store_init(alloc: *const std.mem.Allocator, out: *install_mod.Store) c_int {
    out.* = install_mod.Store.initImpl(alloc.*) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_store_deinit(self: *const install_mod.Store) void {
    install_mod.Store.deinitImpl(self.*);
}
export fn pearl_store_receipt(self: *const install_mod.Store, id_ptr: [*]const u8, id_len: usize, out: *?install_mod.Receipt) c_int {
    out.* = install_mod.Store.receiptImpl(self.*, id_ptr[0..id_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_store_publish(self: *install_mod.Store, package: *const package_mod.Package, origin_ptr: [*]const u8, origin_len: usize, out: *install_mod.Receipt) c_int {
    out.* = install_mod.Store.publishImpl(self, package.*, origin_ptr[0..origin_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_store_remove(self: *install_mod.Store, id_ptr: [*]const u8, id_len: usize) c_int {
    install_mod.Store.removeImpl(self, id_ptr[0..id_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_store_rollback(self: *install_mod.Store, id_ptr: [*]const u8, id_len: usize, out: *install_mod.Receipt) c_int {
    out.* = install_mod.Store.rollbackImpl(self, id_ptr[0..id_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_store_unpack(self: *install_mod.Store, bytes_ptr: [*]const u8, bytes_len: usize, cancel: *gio.Cancellable, out: *package_mod.Package) c_int {
    out.* = install_mod.Store.unpackImpl(self, bytes_ptr[0..bytes_len], cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_discovery_start(self: *discovery_mod.Discovery, app: *gio.Application, context: *anyopaque, changed: *const anyopaque) c_int {
    const cb: *const fn (*anyopaque) void = @ptrCast(@alignCast(changed));
    discovery_mod.Discovery.startImpl(self, app, context, cb) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_discovery_stop(self: *discovery_mod.Discovery) void {
    discovery_mod.Discovery.stopImpl(self);
}
export fn pearl_discovery_request(self: *discovery_mod.Discovery) void {
    discovery_mod.Discovery.requestImpl(self);
}
export fn pearl_gate_advance(self: *publication_mod.Gate) u64 {
    return publication_mod.Gate.advanceImpl(self);
}
export fn pearl_guard_begin(self: *const publication_mod.Guard, cancel: *gio.Cancellable) c_int {
    publication_mod.Guard.beginImpl(self.*, cancel) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_guard_end(self: *const publication_mod.Guard) void {
    publication_mod.Guard.endImpl(self.*);
}
export fn pearl_assets_provider_init(blobs_ptr: [*]const assets_mod.Blob, blobs_len: usize, out: *assets_mod.Provider) c_int {
    out.* = assets_mod.Provider.initImpl(blobs_ptr[0..blobs_len]) catch |err| return dispatch_impl.codeFor(err);
    return 0;
}
export fn pearl_assets_provider_deinit(self: *assets_mod.Provider) void {
    assets_mod.Provider.deinitImpl(self);
}
