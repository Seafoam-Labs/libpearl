//! Generic strict-JSON wire helpers shared by the appearance contract. These
//! mirror the shell's aqueous/entities.zig primitives (which stay with the
//! Aqueous protocol decoder); the library owns only the protocol-agnostic ones.
const std = @import("std");
const Allocator = std.mem.Allocator;

/// Decimal wire identifiers remain exact strings, including leading zeroes.
pub fn decimal(value: []const u8) !void {
    if (value.len == 0 or value.len > 20) return error.InvalidDecimal;
    for (value) |byte| if (byte < '0' or byte > '9') return error.InvalidDecimal;
    _ = std.fmt.parseInt(u64, value, 10) catch return error.InvalidDecimal;
}

pub fn field(value: std.json.Value, name: []const u8) !std.json.Value {
    if (value != .object) return error.InvalidType;
    return value.object.get(name) orelse error.MissingField;
}

/// Strict JSON typing (std.json's generic reader also accepts quoted numbers).
/// Unknown object fields are additive extensions; required nullable fields must exist.
pub fn read(comptime T: type, allocator: Allocator, value: std.json.Value) anyerror!T {
    switch (@typeInfo(T)) {
        .bool => return if (value == .bool) value.bool else error.InvalidType,
        .int => return if (value == .integer) std.math.cast(T, value.integer) orelse error.InvalidRange else error.InvalidType,
        .float => return switch (value) {
            .integer => |v| @floatFromInt(v),
            .float => |v| @floatCast(v),
            else => error.InvalidType,
        },
        .@"enum" => return if (value == .string) std.meta.stringToEnum(T, value.string) orelse error.InvalidEnum else error.InvalidType,
        .optional => |info| return if (value == .null) null else try read(info.child, allocator, value),
        .array => |info| {
            if (value != .array or value.array.items.len != info.len) return error.InvalidRange;
            var result: T = undefined;
            for (&result, value.array.items) |*out, item| out.* = try read(info.child, allocator, item);
            return result;
        },
        .pointer => |info| {
            if (info.child == u8) return if (value == .string) value.string else error.InvalidType;
            if (value != .array) return error.InvalidType;
            const result = try allocator.alloc(info.child, value.array.items.len);
            for (result, value.array.items) |*out, item| out.* = try read(info.child, allocator, item);
            return result;
        },
        .@"struct" => |info| {
            if (value != .object) return error.InvalidType;
            var result: T = undefined;
            inline for (info.field_names, info.field_types, info.field_attrs) |f, FieldType, attrs| {
                if (value.object.get(f)) |item| {
                    @field(result, f) = try read(FieldType, allocator, item);
                } else if (attrs.defaultValue(FieldType)) |default| {
                    @field(result, f) = default;
                } else return error.MissingField;
            }
            return result;
        },
        else => @compileError("Unsupported wire type " ++ @typeName(T)),
    }
}

/// Recursively copy only typed data, never retaining a frame's arena or unknown fields.
pub fn clone(comptime T: type, allocator: Allocator, value: T) Allocator.Error!T {
    switch (@typeInfo(T)) {
        .pointer => |info| {
            const result = try allocator.alloc(info.child, value.len);
            for (result, value) |*out, item| out.* = try clone(info.child, allocator, item);
            return result;
        },
        .optional => |info| return if (value) |v| try clone(info.child, allocator, v) else null,
        .@"struct" => |info| {
            var result: T = undefined;
            inline for (info.field_names, info.field_types) |f, FieldType| @field(result, f) = try clone(FieldType, allocator, @field(value, f));
            return result;
        },
        .@"union" => return switch (value) {
            inline else => |v, tag| @unionInit(T, @tagName(tag), try clone(@TypeOf(v), allocator, v)),
        },
        else => return value,
    }
}

test "fixed protocol arrays enforce length and element types" {
    const a = std.testing.allocator;
    const valid = try std.json.parseFromSlice(std.json.Value, a, "[1,2]", .{});
    defer valid.deinit();
    try std.testing.expectEqual([2]u8{ 1, 2 }, try read([2]u8, a, valid.value));
    try std.testing.expectError(error.InvalidRange, read([3]u8, a, valid.value));
}
