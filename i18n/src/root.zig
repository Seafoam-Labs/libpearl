//! Dependency-free internationalization primitives: GNU MO catalogs, bounded
//! message formatting, locale policy and gettext plurals. Pure std — no GTK —
//! so both the GTK presentation library and the GTK-free translations build can
//! depend on it.
pub const catalog = @import("catalog.zig");
pub const format = @import("format.zig");
pub const locale = @import("locale.zig");
pub const plural = @import("plural.zig");

test {
    _ = @import("catalog.zig");
    _ = @import("format.zig");
    _ = @import("locale.zig");
    _ = @import("plural.zig");
}
