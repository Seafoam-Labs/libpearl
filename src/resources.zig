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
var layer_cache: std.EnumArray(Layer, ?[]const u8) = .initFill(null);

pub const Layer = @import("libpearl_pure").theme.Layer;

extern fn g_file_get_contents(filename: [*:0]const u8, contents: *?[*]u8, length: *usize, err: ?*anyopaque) c_int;
extern fn g_free(mem: ?*anyopaque) void;

/// Allocated by GLib; null when missing.
fn readData(alloc: std.mem.Allocator, name: []const u8) ?[]u8 {
    const path = std.fs.path.join(alloc, &.{ dataDir(), name }) catch return null;
    defer alloc.free(path);
    const z = alloc.dupeSentinel(u8, path, 0) catch return null;
    defer alloc.free(z);
    var contents: ?[*]u8 = null;
    var n: usize = 0;
    if (g_file_get_contents(z, &contents, &n, null) == 0) return null;
    const c = contents orelse return null;
    return c[0..n];
}

/// An older sheet can lack newer components, and a newer minor can use palette
/// roles this build never defines, so only a same-or-later patch is safe.
fn newEnough(installed: []const u8, built: []const u8) bool {
    const have = std.SemanticVersion.parse(std.mem.trim(u8, installed, " \t\r\n")) catch return false;
    const want = std.SemanticVersion.parse(built) catch return false;
    return have.major == want.major and have.minor == want.minor and have.order(want) != .lt;
}

fn installedCurrent(alloc: std.mem.Allocator) bool {
    const text = readData(alloc, "version") orelse return false;
    defer g_free(text.ptr);
    return newEnough(text, @import("libpearl_version").string);
}

/// Component stylesheet bytes: the installed Tier 1 file when it is at least
/// as new as this build, else the embedded bundle. Cached for process
/// lifetime; callers do not free.
pub fn styleCss() []const u8 {
    if (css_cache) |bytes| return bytes;
    css_cache = sheet("style.css");
    return css_cache.?;
}

/// A layer's stylesheet, chosen and cached like `styleCss`.
pub fn layerCss(layer: Layer) []const u8 {
    if (layer_cache.get(layer)) |bytes| return bytes;
    const bytes = switch (layer) {
        inline else => |l| sheet("layers/" ++ @tagName(l) ++ ".css"),
    };
    layer_cache.set(layer, bytes);
    return bytes;
}

fn sheet(comptime name: []const u8) []const u8 {
    const alloc = std.heap.c_allocator;
    if (installedCurrent(alloc)) {
        if (readData(alloc, name)) |bytes| return bytes;
    }
    const raw = @embedFile("libpearl_resources");
    // Extracted once via GIO so the embedded fallback matches the resource path.
    const bytes = glib.Bytes.newStatic(raw.ptr, raw.len);
    defer bytes.unref();
    const resource = gio.Resource.newFromData(bytes, null) orelse return "";
    defer resource.unref();
    const data = resource.lookupData("/org/libpearl/" ++ name, .{}, null) orelse return "";
    defer data.unref();
    var n: usize = 0;
    const ptr = data.getData(&n).?;
    return alloc.dupe(u8, ptr[0..n]) catch "";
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

test "installed stylesheet must be a same-or-later patch of the build" {
    try std.testing.expect(newEnough("0.1.2\n", "0.1.2"));
    try std.testing.expect(newEnough("0.1.5", "0.1.2"));
    try std.testing.expect(!newEnough("0.2.0", "0.1.2"));
    try std.testing.expect(!newEnough("1.1.2", "0.1.2"));
    try std.testing.expect(!newEnough("0.1.1", "0.1.2"));
    try std.testing.expect(!newEnough("0.1.2-nightly", "0.1.2"));
    try std.testing.expect(!newEnough("", "0.1.2"));
}

test "layer rules only match windows that carry the layer's class" {
    inline for (@typeInfo(Layer).@"enum".field_names) |name| {
        const layer = @field(Layer, name);
        const prefix = ".pearl-root.$scope." ++ comptime layer.class();
        const css = layerCss(layer);
        try std.testing.expect(css.len > 0);
        var text: std.ArrayList(u8) = .empty;
        defer text.deinit(std.testing.allocator);
        var rest = css;
        while (std.mem.indexOf(u8, rest, "/*")) |open| {
            try text.appendSlice(std.testing.allocator, rest[0..open]);
            const close = std.mem.indexOfPos(u8, rest, open + 2, "*/") orelse return error.UnclosedComment;
            rest = rest[close + 2 ..];
        }
        try text.appendSlice(std.testing.allocator, rest);
        var start: usize = 0;
        var depth: usize = 0;
        var rules: usize = 0;
        for (text.items, 0..) |c, i| switch (c) {
            '{' => {
                const prelude = std.mem.trim(u8, text.items[start..i], " \t\r\n");
                if (depth == 0 or !std.mem.startsWith(u8, prelude, "@")) {
                    if (!std.mem.startsWith(u8, prelude, "@media")) {
                        var selectors = std.mem.splitScalar(u8, prelude, ',');
                        while (selectors.next()) |selector| {
                            const trimmed = std.mem.trim(u8, selector, " \t\r\n");
                            if (!std.mem.startsWith(u8, trimmed, prefix)) {
                                std.debug.print("unscoped selector: {s}\n", .{trimmed});
                                return error.UnscopedSelector;
                            }
                        }
                        rules += 1;
                    }
                }
                depth += 1;
                start = i + 1;
            },
            '}' => {
                depth -= 1;
                start = i + 1;
            },
            ';' => if (depth <= 1) {
                start = i + 1;
            },
            else => {},
        };
        try std.testing.expectEqual(@as(usize, 0), depth);
        try std.testing.expect(rules > 0);
    }
}
