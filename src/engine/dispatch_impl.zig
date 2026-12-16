//! Impl side of the engine boundary: compiled only into the core shared
//! library (engine_impl = true). Maps dispatch ops onto engine functions.
const std = @import("std");
const gio = @import("gio2");
const io = @import("io.zig");
const dispatch = @import("dispatch.zig");
const a = std.heap.c_allocator;

fn fail(out: *dispatch.Result, code: c_int, msg: []const u8) void {
    out.* = .{ .code = code, .json = null, .msg = a.dupeSentinel(u8, msg, 0) catch null };
}

pub fn codeFor(err: anyerror) c_int {
    return dispatch.errIndex(err);
}

fn empty() std.json.Value {
    return .{ .object = .{} };
}

pub fn handle(op: []const u8, input: []const u8, out: *dispatch.Result) void {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const alloc = arena.allocator();
    const parsed = std.json.parseFromSlice(std.json.Value, alloc, input, .{}) catch return fail(out, codeFor(error.InvalidDocument), "invalid input JSON");
    const value = run(alloc, op, parsed.value.object) catch |err| return fail(out, codeFor(err), @errorName(err));
    const text = std.json.Stringify.valueAlloc(a, value, .{}) catch return fail(out, codeFor(error.OutOfMemory), "out of memory");
    defer a.free(text);
    const z = a.dupeSentinel(u8, text, 0) catch return fail(out, codeFor(error.OutOfMemory), "out of memory");
    out.* = .{ .code = 0, .json = z, .msg = null };
}

fn run(alloc: std.mem.Allocator, op: []const u8, o: std.json.ObjectMap) !std.json.Value {
    if (std.mem.eql(u8, op, "io.read")) {
        const path = try alloc.dupeSentinel(u8, o.get("path").?.string, 0);
        const limit: ?usize = if (o.get("limit")) |v| (if (v == .null) null else @intCast(v.integer)) else null;
        const r = try io.readImpl(alloc, path, limit, dispatch.ptrCancel(@intCast(o.get("cancel").?.integer)));
        var m: std.json.ObjectMap = .{};
        try m.put(alloc, "bytes", .{ .string = try dispatch.b64(alloc, r.bytes) });
        // Copy into the arena: r dies when run() returns, but handle()
        // serializes the response afterwards.
        try m.put(alloc, "hash", .{ .string = try alloc.dupe(u8, &r.hash) });
        try m.put(alloc, "missing", .{ .bool = r.missing });
        if (r.etag) |e| try m.put(alloc, "etag", .{ .string = e });
        return .{ .object = m };
    }
    if (std.mem.eql(u8, op, "io.mkdir")) {
        const path = try alloc.dupeSentinel(u8, o.get("path").?.string, 0);
        try io.mkdirImpl(path);
        return empty();
    }
    if (std.mem.eql(u8, op, "io.replace")) {
        const path = try alloc.dupeSentinel(u8, o.get("path").?.string, 0);
        const bytes = try dispatch.unb64(alloc, o.get("bytes").?.string);
        const expected = try io.readFromJson(alloc, o.get("expected").?.object);
        try io.replaceImpl(path, bytes, expected, dispatch.ptrCancel(@intCast(o.get("cancel").?.integer)));
        return empty();
    }
    if (std.mem.eql(u8, op, "io.atomic")) {
        const path = try alloc.dupeSentinel(u8, o.get("path").?.string, 0);
        const bytes = try dispatch.unb64(alloc, o.get("bytes").?.string);
        try io.atomicImpl(path, bytes, o.get("exclusive").?.bool);
        return empty();
    }
    if (std.mem.eql(u8, op, "io.directory")) {
        const fd = try io.directoryImpl(alloc, o.get("path").?.string, o.get("create").?.bool);
        var m: std.json.ObjectMap = .{};
        try m.put(alloc, "fd", .{ .integer = fd });
        return .{ .object = m };
    }
    return error.Unsupported;
}
