//! Small std-only validation helpers shared by the theme engine. These were
//! absorbed from the shell's preferences module so the library never depends
//! on shell configuration (breaking the former preferences <-> theme cycle).
const std = @import("std");

pub fn hex(s: []const u8) bool {
    if (s.len != 7 or s[0] != '#') return false;
    for (s[1..]) |ch| if (!std.ascii.isHex(ch)) return false;
    return true;
}

pub fn boundedJson(bytes: []const u8, max: usize, max_depth: usize) !void {
    if (bytes.len > max or !std.unicode.utf8ValidateSlice(bytes)) return error.InvalidConfig;
    // Bound nesting before allocating a DOM (including unknown fields).
    var depth: usize = 0;
    var quoted = false;
    var escaped = false;
    for (bytes) |ch| {
        if (quoted) {
            if (escaped) escaped = false else if (ch == '\\') escaped = true else if (ch == '"') quoted = false;
        } else switch (ch) {
            '"' => quoted = true,
            '{', '[' => {
                depth += 1;
                if (depth > max_depth) return error.InvalidConfig;
            },
            '}', ']' => {
                if (depth == 0) return error.InvalidConfig;
                depth -= 1;
            },
            else => {},
        }
    }
}

test "hex and boundedJson reject malformed input" {
    try std.testing.expect(hex("#a1b2c3"));
    try std.testing.expect(!hex("a1b2c3"));
    try std.testing.expect(!hex("#gggggg"));
    try boundedJson("{\"a\":[1,2]}", 1024, 4);
    try std.testing.expectError(error.InvalidConfig, boundedJson("{\"a\":[1,2]}", 4, 4));
    try std.testing.expectError(error.InvalidConfig, boundedJson("{{{{", 1024, 2));
}
