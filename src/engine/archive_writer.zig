//! Native author tooling: reproducible metadata, ordinary files only, exclusive output.
const std = @import("std");
const impl_mode = @import("build_options");
const dispatch = @import("dispatch.zig");
const model = @import("libpearl_pure").package_model;
const c = @import("pearl_archive");
const pkg = @import("package.zig");
/// Packs any list of `{ path, bytes }` members: theme packages and appearance
/// bundles share one reproducible archive format.
pub fn pack(a: std.mem.Allocator, files: anytype) ![]const u8 {
    const concrete = try a.alloc(pkg.File, files.len);
    defer a.free(concrete);
    for (files, 0..) |f, i| concrete[i] = .{ .path = f.path, .bytes = f.bytes };
    if (impl_mode.engine_impl) return packImpl(a, concrete);
    var out: []const u8 = undefined;
    const rc = pearl_archive_writer_pack(&a, concrete.ptr, concrete.len, &out);
    if (rc != 0) return dispatch.codeError(rc);
    return out;
}
extern fn pearl_archive_writer_pack(a: *const std.mem.Allocator, files_ptr: [*]const pkg.File, files_len: usize, out: *[]const u8) c_int;
pub fn packImpl(a: std.mem.Allocator, files: []const pkg.File) ![]const u8 {
    const archive = c.archive_write_new() orelse return error.ThemeArchive;
    defer _ = c.archive_write_free(archive);
    if (c.archive_write_set_format_pax_restricted(archive) != c.ARCHIVE_OK or c.archive_write_add_filter_gzip(archive) != c.ARCHIVE_OK) return error.ThemeArchive;
    if (c.archive_write_set_filter_option(archive, "gzip", "timestamp", null) != c.ARCHIVE_OK) return error.ThemeArchive;
    const output = try a.alloc(u8, model.max_bytes);
    var used: usize = 0;
    if (c.archive_write_open_memory(archive, output.ptr, output.len, &used) != c.ARCHIVE_OK) return error.ThemeArchive;
    for (files) |file| {
        const entry = c.archive_entry_new() orelse return error.OutOfMemory;
        defer c.archive_entry_free(entry);
        c.archive_entry_set_pathname(entry, try a.dupeSentinel(u8, file.path, 0));
        c.archive_entry_set_filetype(entry, 0o100000);
        c.archive_entry_set_perm(entry, 0o644);
        c.archive_entry_set_size(entry, @intCast(file.bytes.len));
        c.archive_entry_set_mtime(entry, 0, 0);
        c.archive_entry_set_uid(entry, 0);
        c.archive_entry_set_gid(entry, 0);
        if (c.archive_write_header(archive, entry) != c.ARCHIVE_OK) return error.ThemeArchive;
        var pos: usize = 0;
        while (pos < file.bytes.len) {
            const written = c.archive_write_data(archive, file.bytes[pos..].ptr, file.bytes.len - pos);
            if (written <= 0) return error.ThemeArchive;
            pos += @intCast(written);
        }
    }
    if (c.archive_write_close(archive) != c.ARCHIVE_OK) return error.ThemeArchiveLimit;
    return output[0..used];
}
