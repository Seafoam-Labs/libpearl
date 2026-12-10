const std = @import("std");
const impl_mode = @import("build_options");
const dispatch = @import("dispatch.zig");
const selection = @import("libpearl_pure").selection;
const palette = @import("libpearl_pure").theme;
const style = @import("libpearl_pure").style;
const catalog = @import("catalog.zig");
pub const Resolved = struct {
    palette_api: u32 = 1,
    style_api: u32 = 1,
    palette: ?palette.Palette = null,
    tokens: style.Tokens = .{},
    css: []const u8 = "",
    palette_css: []const u8 = "",
    digest: []const u8 = "",
    images: []const @import("assets.zig").Image = &.{},
    blobs: []const @import("assets.zig").Blob = &.{},
    pub fn jsonStringify(self: Resolved, writer: *std.json.Stringify) !void {
        try writer.beginObject();
        inline for (@typeInfo(Resolved).@"struct".field_names) |field| {
            if (comptime !std.mem.eql(u8, field, "blobs")) {
                if (comptime std.mem.eql(u8, field, "images")) {
                    if (self.images.len > 0) {
                        try writer.objectField(field);
                        try writer.write(self.images);
                    }
                } else if (comptime std.mem.eql(u8, field, "palette_css")) {
                    if (self.palette_css.len > 0) {
                        try writer.objectField(field);
                        try writer.write(self.palette_css);
                    }
                } else {
                    try writer.objectField(field);
                    try writer.write(@field(self, field));
                }
            }
        }
        try writer.endObject();
    }
};
pub fn resolve(a: std.mem.Allocator, p: selection.Theme, c: catalog.Catalog, check_revision: bool) !Resolved {
    if (impl_mode.engine_impl) return resolveImpl(a, p, c, check_revision);
    var out: Resolved = undefined;
    const rc = pearl_resolve_resolve(&a, &p, &c, check_revision, &out);
    if (rc != 0) return dispatch.codeError(rc);
    return out;
}
extern fn pearl_resolve_resolve(a: *const std.mem.Allocator, p: *const selection.Theme, c: *const catalog.Catalog, check_revision: bool, out: *Resolved) c_int;
pub fn resolveImpl(a: std.mem.Allocator, p: selection.Theme, c: catalog.Catalog, check_revision: bool) !Resolved {
    if (p.mode == .gtk) return .{};
    if (check_revision and p.catalog_revision.len != 0 and !std.mem.eql(u8, p.catalog_revision, &c.revision)) return error.ThemeCatalogChanged;
    const active = if (p.package_id.len > 0) (try c.get(p.package_id)).package else null;
    var result: Resolved = .{ .digest = try a.dupe(u8, &c.revision) };
    if (p.mode == .package) {
        const entry = try c.get(if (p.palette_id.len > 0) p.palette_id else p.package_id);
        if (entry.palette_file) |file| {
            result.palette = if (p.variant == .dark) file.document.dark else file.document.light;
            result.palette_css = try @import("libpearl_pure").palette_resolver.shellCss(a, file.document, p.variant == .light);
        } else {
            const selected = entry.package.?;
            result.palette = (if (p.variant == .dark) selected.dark else selected.light) orelse return error.ThemeVariantUnavailable;
            if (selected.palette_hover) |hover| result.palette_css = try @import("libpearl_pure").palette_resolver.hoverCss(a, if (p.variant == .light) hover.light else hover.dark);
        }
    }
    if (!std.mem.eql(u8, p.style_id, "pearl.default")) {
        const selected = if (p.style_id.len > 0) (try c.get(p.style_id)).package else active;
        if (p.style_id.len > 0 and selected == null) return error.ThemeStyleUnavailable;
        if (selected) |s| {
            if (p.style_id.len > 0 and s.manifest.style == null) return error.ThemeStyleUnavailable;
            result.tokens = s.tokens;
            result.css = s.css;
            if (s.images.len > 0) {
                const entry = try c.get(s.manifest.id);
                const captured = try @import("package.zig").load(a, entry.path);
                if (!std.mem.eql(u8, &captured.digest, &s.digest)) return error.ThemeCatalogChanged;
                result.style_api = 2;
                result.images = captured.images;
                result.blobs = captured.blobs;
            }
        }
    }
    return result;
}
