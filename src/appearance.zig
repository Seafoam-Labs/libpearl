//! Read-only committed appearance, shared by backend and frontend. No draft/file IO.
const std = @import("std");
const selection = @import("selection.zig");
const theme = @import("theme/theme.zig");
const style = @import("theme/style.zig");
const asset_model = @import("theme/asset_model.zig");
const wire = @import("wire.zig");

pub const Snapshot = struct {
    revision: u64 = 0,
    mode: selection.Mode = .static,
    variant: selection.Variant = .dark,
    gtk_name: []const u8 = "",
    font: []const u8 = "",
    font_size: u8 = 14,
    density: selection.Density = .normal,
    reduced_motion: bool = false,
    palette: theme.Palette = theme.dark,
    style_tokens: style.Tokens = .{},
    style_css: []const u8 = "",
    images: []const asset_model.Image = &.{},
    pub fn jsonStringify(self: Snapshot, writer: *std.json.Stringify) !void {
        try writer.beginObject();
        inline for (@typeInfo(Snapshot).@"struct".field_names) |field| {
            try writer.objectField(field);
            if (comptime std.mem.eql(u8, field, "revision")) {
                var buf: [20]u8 = undefined;
                try writer.write(std.fmt.bufPrint(&buf, "{d}", .{self.revision}) catch unreachable);
            } else try writer.write(@field(self, field));
        }
        try writer.endObject();
    }
    pub fn read(alloc: std.mem.Allocator, value: std.json.Value) !Snapshot {
        var result: Snapshot = .{};
        inline for (@typeInfo(Snapshot).@"struct".field_names) |field| {
            if (comptime std.mem.eql(u8, field, "style_tokens") or std.mem.eql(u8, field, "style_css") or std.mem.eql(u8, field, "images")) {
                if (value.object.get(field)) |v| @field(result, field) = try wire.read(@FieldType(Snapshot, field), alloc, v);
            } else if (comptime std.mem.eql(u8, field, "revision")) {
                const v = try wire.field(value, field);
                const text = try wire.read([]const u8, alloc, v);
                try wire.decimal(text);
                result.revision = try std.fmt.parseInt(u64, text, 10);
            } else @field(result, field) = try wire.read(@FieldType(Snapshot, field), alloc, try wire.field(value, field));
        }
        return result;
    }
};

test "committed appearance preserves full-width revision on the wire" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const alloc = arena.allocator();
    const original: Snapshot = .{ .revision = std.math.maxInt(u64), .font_size = 24 };
    const json = try std.json.Stringify.valueAlloc(alloc, original, .{});
    const value = try std.json.parseFromSliceLeaky(std.json.Value, alloc, json, .{});
    try std.testing.expectEqualStrings("18446744073709551615", value.object.get("revision").?.string);
    const decoded = try Snapshot.read(alloc, value);
    try std.testing.expectEqual(original.revision, decoded.revision);
    try std.testing.expectEqual(original.font_size, decoded.font_size);
}
