//! Client side of the engine boundary (Tier 2-Z, decision (a)): the
//! pearl-themes module compiles engine files with `engine_impl = false`, so
//! stateful functions marshal through `pearl_themes_dispatch` into the core
//! shared library. Types and pure functions stay source-shared. Same-process
//! lockstep: GIO cancellable pointers cross as integer addresses.
const std = @import("std");

pub const Result = extern struct {
    code: c_int,
    json: ?[*:0]u8,
    msg: ?[*:0]u8,
};

pub const Error = error{
    InvalidDocument,
    Io,
    Integrity,
    CatalogChanged,
    ProfileCorrupt,
    Network,
    Unsupported,
    Conflict,
    Cancelled,
    InvalidResponse,
};

extern fn pearl_themes_dispatch(op: [*:0]const u8, input: [*:0]const u8, out: *Result) callconv(.c) void;

pub fn codeError(code: c_int) Error {
    return switch (code) {
        1 => error.InvalidDocument,
        2 => error.Io,
        3 => error.Integrity,
        4 => error.CatalogChanged,
        5 => error.ProfileCorrupt,
        6 => error.Network,
        7 => error.Unsupported,
        8 => error.Conflict,
        9 => error.Cancelled,
        else => error.InvalidResponse,
    };
}

/// Call an engine operation in the core; returns the parsed output JSON.
/// The returned parse is owned by `alloc`.
pub fn call(alloc: std.mem.Allocator, op: []const u8, input: anytype) Error!std.json.Parsed(std.json.Value) {
    const text = std.json.Stringify.valueAlloc(alloc, input, .{}) catch return error.InvalidDocument;
    defer alloc.free(text);
    const z = alloc.dupeSentinel(u8, text, 0) catch return error.InvalidDocument;
    defer alloc.free(z);
    const oz = alloc.dupeSentinel(u8, op, 0) catch return error.InvalidDocument;
    defer alloc.free(oz);
    var res: Result = .{ .code = 0, .json = null, .msg = null };
    pearl_themes_dispatch(oz, z, &res);
    if (res.code != 0) return codeError(res.code);
    const j = res.json orelse return error.InvalidResponse;
    const span = std.mem.span(j);
    defer std.heap.c_allocator.free(span);
    return std.json.parseFromSlice(std.json.Value, alloc, span, .{}) catch return error.InvalidResponse;
}

pub fn cancelPtr(cancel: anytype) u64 {
    const p = cancel orelse return 0;
    return @intFromPtr(p);
}

pub fn ptrCancel(v: u64) ?*@import("gio2").Cancellable {
    if (v == 0) return null;
    return @ptrFromInt(@as(usize, @intCast(v)));
}

pub fn b64(alloc: std.mem.Allocator, bytes: []const u8) Error![]const u8 {
    const enc = std.base64.standard.Encoder;
    const buf = alloc.alloc(u8, enc.calcSize(bytes.len)) catch return error.InvalidDocument;
    return enc.encode(buf, bytes);
}

pub fn unb64(alloc: std.mem.Allocator, text: []const u8) Error![]const u8 {
    const dec = std.base64.standard.Decoder;
    const n = dec.calcSizeForSlice(text) catch return error.InvalidDocument;
    const buf = alloc.alloc(u8, n) catch return error.InvalidDocument;
    dec.decode(buf, text) catch return error.InvalidDocument;
    return buf;
}
