//! Regular-file I/O with optional bounds, optimistic replacement, private snapshots.
const std = @import("std");
const gio = @import("gio2");
const glib = @import("glib2");
const impl_mode = @import("build_options");
const dispatch = @import("dispatch.zig");
const sha256 = @import("libpearl_pure").sha256;
pub const a = std.heap.c_allocator;
pub const Read = struct { bytes: []const u8, etag: ?[:0]const u8 = null, missing: bool = false, hash: [64]u8 };

fn readJson(alloc: std.mem.Allocator, r: Read) !std.json.Value {
    return .{
        .object = blk: {
            var m: std.json.ObjectMap = .{};
            try m.put(alloc, "bytes", .{ .string = try dispatch.b64(alloc, r.bytes) });
            // Copy into the arena: the by-value r dies when this function returns,
            // but the caller serializes the result afterwards.
            try m.put(alloc, "hash", .{ .string = try alloc.dupe(u8, &r.hash) });
            try m.put(alloc, "missing", .{ .bool = r.missing });
            if (r.etag) |e| try m.put(alloc, "etag", .{ .string = e });
            break :blk m;
        },
    };
}
pub fn readFromJson(alloc: std.mem.Allocator, o: std.json.ObjectMap) !Read {
    const hash_text = o.get("hash").?.string;
    var hash: [64]u8 = undefined;
    @memcpy(&hash, hash_text[0..64]);
    return .{
        .bytes = try dispatch.unb64(alloc, o.get("bytes").?.string),
        .etag = if (o.get("etag")) |e| try alloc.dupeSentinel(u8, e.string, 0) else null,
        .missing = o.get("missing").?.bool,
        .hash = hash,
    };
}
pub fn digest(bytes: []const u8) [64]u8 {
    @setEvalBranchQuota(10000);
    var raw: [32]u8 = undefined;
    sha256.Sha256.hash(bytes, &raw, .{});
    return std.fmt.bytesToHex(raw, .lower);
}
fn etag(alloc: std.mem.Allocator, path: [:0]const u8) ![:0]const u8 {
    const file = gio.File.newForPath(path);
    defer file.unref();
    const info = file.queryInfo("etag::value", .{ .nofollow_symlinks = true }, null, null) orelse return error.ReadFailed;
    defer info.unref();
    return alloc.dupeSentinel(u8, std.mem.span(info.getEtag() orelse return error.ReadFailed), 0);
}
pub fn read(alloc: std.mem.Allocator, path: [:0]const u8, limit: ?usize, cancel: ?*gio.Cancellable) !Read {
    if (impl_mode.engine_impl) return readImpl(alloc, path, limit, cancel);
    var parsed = try dispatch.call(alloc, "io.read", .{ .path = path, .limit = limit, .cancel = dispatch.cancelPtr(cancel) });
    defer parsed.deinit();
    return readFromJson(alloc, parsed.value.object);
}
pub fn readImpl(alloc: std.mem.Allocator, path: [:0]const u8, limit: ?usize, cancel: ?*gio.Cancellable) !Read {
    const fd = std.c.open(path, .{ .ACCMODE = .RDONLY, .CLOEXEC = true, .NONBLOCK = true, .NOFOLLOW = true }, @as(c_uint, 0));
    if (fd < 0) {
        if (std.posix.errno(fd) == .NOENT) return .{ .bytes = "", .missing = true, .hash = digest("missing") };
        return error.ReadFailed;
    }
    defer _ = std.c.close(fd);
    var stat: std.os.linux.Statx = undefined;
    if (std.os.linux.statx(fd, "", std.os.linux.AT.EMPTY_PATH, .{ .TYPE = true, .SIZE = true }, &stat) != 0 or !stat.mask.TYPE or !stat.mask.SIZE or stat.mode & std.c.S.IFMT != std.c.S.IFREG) return error.InvalidFile;
    if (limit) |max| if (stat.size > max) return error.InvalidFile;
    const tag = try etag(alloc, path);
    // Unrestricted reads allocate for the observed file size. The extra byte
    // detects growth during the read instead of returning a partial snapshot.
    const capacity = limit orelse (std.math.cast(usize, stat.size) orelse return error.OutOfMemory);
    const bytes = try alloc.alloc(u8, std.math.add(usize, capacity, 1) catch return error.OutOfMemory);
    var used: usize = 0;
    while (used < bytes.len) {
        if (cancel) |c| if (c.isCancelled() != 0) return error.Cancelled;
        const n = std.c.read(fd, bytes[used..].ptr, @min(65536, bytes.len - used));
        if (n < 0) return error.ReadFailed;
        if (n == 0) break;
        used += @intCast(n);
    }
    if (used > capacity) return if (limit != null) error.FileTooLarge else error.Conflict;
    const after = try etag(alloc, path);
    if (!std.mem.eql(u8, tag, after)) return error.Conflict;
    return .{ .bytes = bytes[0..used], .etag = tag, .hash = digest(bytes[0..used]) };
}
pub fn mkdir(path: [:0]const u8) !void {
    if (impl_mode.engine_impl) return mkdirImpl(path);
    var parsed = try dispatch.call(a, "io.mkdir", .{ .path = path });
    parsed.deinit();
}
pub fn mkdirImpl(path: [:0]const u8) !void {
    if (glib.mkdirWithParents(path, 0o700) != 0) return error.CreateDirectoryFailed;
}
/// GIO checks etag again at replacement; first creation uses link's no-replace guarantee.
pub fn replace(path: [:0]const u8, bytes: []const u8, expected: Read, cancel: ?*gio.Cancellable) !void {
    if (impl_mode.engine_impl) return replaceImpl(path, bytes, expected, cancel);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const alloc = arena.allocator();
    var parsed = try dispatch.call(alloc, "io.replace", .{ .path = path, .bytes = try dispatch.b64(alloc, bytes), .expected = try readJson(alloc, expected), .cancel = dispatch.cancelPtr(cancel) });
    parsed.deinit();
}
pub fn replaceImpl(path: [:0]const u8, bytes: []const u8, expected: Read, cancel: ?*gio.Cancellable) !void {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const disk = try read(arena.allocator(), path, 131072, cancel);
    if (!std.mem.eql(u8, &disk.hash, &expected.hash)) return error.Conflict;
    if (cancel) |c| if (c.isCancelled() != 0) return error.Cancelled;
    if (disk.missing) return atomic(path, bytes, true);
    const file = gio.File.newForPath(path);
    defer file.unref();
    var err: ?*glib.Error = null;
    const ok = file.replaceContents(bytes.ptr, bytes.len, disk.etag.?, 0, .{ .private = true, .replace_destination = true }, null, cancel, &err);
    if (err) |e| {
        defer e.free();
        if (e.matches(gio.ioErrorQuark(), @backingInt(gio.IOErrorEnum.wrong_etag)) != 0) return error.Conflict;
    }
    if (ok == 0) return error.SaveFailed;
}
pub fn atomic(path: [:0]const u8, bytes: []const u8, exclusive: bool) !void {
    if (impl_mode.engine_impl) return atomicImpl(path, bytes, exclusive);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const alloc = arena.allocator();
    var parsed = try dispatch.call(alloc, "io.atomic", .{ .path = path, .bytes = try dispatch.b64(alloc, bytes), .exclusive = exclusive });
    parsed.deinit();
}
pub fn atomicImpl(path: [:0]const u8, bytes: []const u8, exclusive: bool) !void {
    const temp = try std.fmt.allocPrintSentinel(a, "{s}.XXXXXX", .{path}, 0);
    defer a.free(temp);
    const fd = glib.mkstempFull(temp, @bitCast(std.c.O{ .ACCMODE = .RDWR, .CLOEXEC = true }), 0o600);
    if (fd < 0) return error.SaveFailed;
    defer _ = std.c.close(fd);
    defer _ = std.c.unlink(temp);
    var offset: usize = 0;
    while (offset < bytes.len) {
        const n = std.c.write(fd, bytes[offset..].ptr, bytes.len - offset);
        if (n <= 0) return error.SaveFailed;
        offset += @intCast(n);
    }
    if (std.c.fsync(fd) != 0) return error.SaveFailed;
    if (exclusive) {
        if (std.c.link(temp, path) != 0) return error.Conflict;
    } else if (std.c.rename(temp, path) != 0) return error.SaveFailed;
    const parent = try a.dupeSentinel(u8, std.fs.path.dirname(path) orelse "/", 0);
    defer a.free(parent);
    const dir = std.c.open(parent, .{ .ACCMODE = .RDONLY, .DIRECTORY = true, .CLOEXEC = true }, @as(c_uint, 0));
    if (dir >= 0) {
        defer _ = std.c.close(dir);
        if (std.c.fsync(dir) != 0) return error.SaveFailed;
    }
}
/// Open a directory by absolute path component-wise without following links,
/// optionally creating missing components. Shared by asset storage and Qt.
pub fn directory(alloc: std.mem.Allocator, path: []const u8, create: bool) !c_int {
    if (impl_mode.engine_impl) return directoryImpl(alloc, path, create);
    var parsed = try dispatch.call(alloc, "io.directory", .{ .path = path, .create = create });
    defer parsed.deinit();
    return @intCast(parsed.value.object.get("fd").?.integer);
}
pub fn directoryImpl(alloc: std.mem.Allocator, path: []const u8, create: bool) !c_int {
    if (path.len == 0 or path[0] != '/' or path.len > 4096) return error.InvalidQtPath;
    var fd = std.c.open("/", .{ .ACCMODE = .RDONLY, .DIRECTORY = true, .CLOEXEC = true }, @as(c_uint, 0));
    if (fd < 0) return error.QtDirectoryUnavailable;
    errdefer _ = std.c.close(fd);
    var parts = std.mem.tokenizeScalar(u8, path, '/');
    while (parts.next()) |part| {
        if (std.mem.eql(u8, part, ".") or std.mem.eql(u8, part, "..")) return error.InvalidQtPath;
        const z = try alloc.dupeSentinel(u8, part, 0);
        var next = std.c.openat(fd, z, .{ .ACCMODE = .RDONLY, .DIRECTORY = true, .CLOEXEC = true, .NOFOLLOW = true }, @as(c_uint, 0));
        if (next < 0 and std.posix.errno(next) == .NOENT and create) {
            if (std.c.mkdirat(fd, z, 0o700) != 0 and std.posix.errno(-1) != .EXIST) return error.QtDirectoryUnavailable;
            next = std.c.openat(fd, z, .{ .ACCMODE = .RDONLY, .DIRECTORY = true, .CLOEXEC = true, .NOFOLLOW = true }, @as(c_uint, 0));
        }
        if (next < 0) return error.QtDirectoryUnavailable;
        _ = std.c.close(fd);
        fd = next;
    }
    return fd;
}
