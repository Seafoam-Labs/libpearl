//! Core-owned resource loading: Tier 1 installed data with embedded fallback.
//! Kept separate from root.zig so the core module never compiles the pure
//! contract files owned by the facade module.
const std = @import("std");
const gio = @import("gio2");
const glib = @import("glib2");

var initialized = false;

/// Tier 1 data directory: installed stylesheet/icons override the embedded
/// bundle so visual updates flow without rebuilding consumers. Overridable
/// for tests and private prefixes.
pub fn dataDir() [:0]const u8 {
    const S = struct {
        var cached: ?[:0]const u8 = null;
    };
    if (S.cached) |dir| return dir;
    const alloc = std.heap.c_allocator;
    const dir = if (std.c.getenv("PEARL_LIBPEARL_DATA")) |env|
        alloc.dupeSentinel(u8, std.mem.span(env), 0) catch "/usr/share/libpearl/1"
    else
        "/usr/share/libpearl/1";
    S.cached = dir;
    return dir;
}

var css_cache: ?[]const u8 = null;

extern fn g_file_get_contents(filename: [*:0]const u8, contents: *?[*]u8, length: *usize, err: ?*anyopaque) c_int;

/// Component stylesheet bytes: installed Tier 1 file when present, else the
/// embedded bundle. Cached for process lifetime; callers do not free.
pub fn styleCss() []const u8 {
    if (css_cache) |bytes| return bytes;
    const alloc = std.heap.c_allocator;
    const path = std.fs.path.join(alloc, &.{ dataDir(), "style.css" }) catch null;
    if (path) |p| {
        defer alloc.free(p);
        const z = alloc.dupeSentinel(u8, p, 0) catch null;
        if (z) |zp| {
            defer alloc.free(zp);
            var contents: ?[*]u8 = null;
            var n: usize = 0;
            if (g_file_get_contents(zp, &contents, &n, null) != 0) {
                if (contents) |c| {
                    css_cache = c[0..n];
                    return c[0..n];
                }
            }
        }
    }
    const raw = @embedFile("libpearl_resources");
    // The bundle stores the stylesheet at /org/libpearl/style.css; extract it
    // once via GIO so the embedded fallback matches the resource path.
    const bytes = glib.Bytes.newStatic(raw.ptr, raw.len);
    defer bytes.unref();
    const resource = gio.Resource.newFromData(bytes, null) orelse return raw;
    defer resource.unref();
    const data = resource.lookupData("/org/libpearl/style.css", .{}, null) orelse return raw;
    defer data.unref();
    var n: usize = 0;
    const ptr = data.getData(&n).?;
    const copy = alloc.dupe(u8, ptr[0..n]) catch return raw;
    css_cache = copy;
    return copy;
}

/// Register the library GResource bundle (component stylesheet and icon set)
/// once per process. Idempotent. Call before looking up any `/org/libpearl`
/// resource.
pub fn init() void {
    if (initialized) return;
    initialized = true;
    const raw = @embedFile("libpearl_resources");
    const bytes = glib.Bytes.newStatic(raw.ptr, raw.len);
    defer bytes.unref();
    const resource = gio.Resource.newFromData(bytes, null) orelse return;
    gio.resourcesRegister(resource);
}
