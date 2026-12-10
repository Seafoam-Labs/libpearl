//! Latest accepted editable colors, bound to committed selection and style.
const std = @import("std");
const impl_mode = @import("build_options");
const dispatch = @import("dispatch.zig");
const io = @import("io.zig");
const selection = @import("libpearl_pure").selection;
const model = @import("libpearl_pure").package_model;
pub const Record = struct {
    compiler: u32 = @import("libpearl_pure").palette_model.compiler_version,
    selection: []const u8,
    source: @import("libpearl_pure").palette_model.Source,
    custom: @import("resolve.zig").Resolved,
};
pub fn key(a: std.mem.Allocator, p: selection.Theme) ![]const u8 {
    return a.dupe(u8, &model.hash(try std.json.Stringify.valueAlloc(a, .{ .mode = p.mode, .variant = p.variant, .package = p.package_id, .palette = p.palette_id, .style = p.style_id }, .{})));
}
pub fn load(a: std.mem.Allocator, dir: []const u8, p: selection.Theme) !?Record {
    if (impl_mode.engine_impl) return loadImpl(a, dir, p);
    var out: ?Record = undefined;
    const rc = pearl_palette_runtime_load(&a, dir.ptr, dir.len, &p, &out);
    if (rc != 0) return dispatch.codeError(rc);
    return out;
}
extern fn pearl_palette_runtime_load(a: *const std.mem.Allocator, dir_ptr: [*]const u8, dir_len: usize, p: *const selection.Theme, out: *?Record) c_int;
pub fn loadImpl(a: std.mem.Allocator, dir: []const u8, p: selection.Theme) !?Record {
    const saved = try io.read(a, try std.fmt.allocPrintSentinel(a, "{s}/local-palette-runtime.json", .{dir}, 0), 131072, null);
    if (saved.missing) return null;
    const envelope = try model.parse(struct { bytes: []const u8, digest: []const u8 }, a, saved.bytes, 131072);
    if (!std.mem.eql(u8, envelope.digest, &model.hash(envelope.bytes))) return error.ThemeSnapshotCorrupt;
    const record = try model.parse(Record, a, envelope.bytes, 131072);
    if (record.compiler != @import("libpearl_pure").palette_model.compiler_version or !std.mem.eql(u8, record.selection, try key(a, p))) return null;
    return record;
}
pub fn save(a: std.mem.Allocator, dir: []const u8, p: selection.Theme, source: @import("libpearl_pure").palette_model.Source, custom: @import("resolve.zig").Resolved) !void {
    if (impl_mode.engine_impl) return saveImpl(a, dir, p, source, custom);
    const rc = pearl_palette_runtime_save(&a, dir.ptr, dir.len, &p, &source, &custom);
    if (rc != 0) return dispatch.codeError(rc);
}
extern fn pearl_palette_runtime_save(a: *const std.mem.Allocator, dir_ptr: [*]const u8, dir_len: usize, p: *const selection.Theme, source: *const @import("libpearl_pure").palette_model.Source, custom: *const @import("resolve.zig").Resolved) c_int;
pub fn saveImpl(a: std.mem.Allocator, dir: []const u8, p: selection.Theme, source: @import("libpearl_pure").palette_model.Source, custom: @import("resolve.zig").Resolved) !void {
    const bytes = try std.json.Stringify.valueAlloc(a, Record{ .selection = try key(a, p), .source = source, .custom = custom }, .{});
    const envelope = try std.json.Stringify.valueAlloc(a, .{ .bytes = bytes, .digest = model.hash(bytes)[0..] }, .{});
    if (envelope.len > 131072) return error.ThemeSnapshotLimit;
    try io.atomic(try std.fmt.allocPrintSentinel(a, "{s}/local-palette-runtime.json", .{dir}, 0), envelope, false);
}
