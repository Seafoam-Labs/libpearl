//! Single ownership of the pure contract files: no GTK, no core linkage, so
//! both the core shared library and the consumer-side facades can import it
//! without duplicating files across modules.
pub const util = @import("util.zig");
pub const safe_text = @import("safe_text.zig");
pub const sha256 = @import("crypto/sha256.zig");
pub const theme = @import("theme/theme.zig");
pub const style = @import("theme/style.zig");
pub const palette_model = @import("theme/palette_model.zig");
pub const palette_resolver = @import("theme/palette_resolver.zig");
pub const render_data = @import("theme/render_data.zig");
pub const package_model = @import("theme/package_model.zig");
pub const terminal_colors = @import("theme/terminal_colors.zig");
pub const asset_model = @import("theme/asset_model.zig");
pub const progress = @import("theme/progress.zig");
pub const selection = @import("selection.zig");
pub const wire = @import("wire.zig");
pub const appearance = @import("appearance.zig");

test {
    _ = @import("util.zig");
    _ = @import("safe_text.zig");
    _ = @import("crypto/sha256.zig");
    _ = @import("theme/theme.zig");
    _ = @import("theme/style.zig");
    _ = @import("theme/package_model.zig");
    _ = @import("theme/palette_model.zig");
    _ = @import("theme/palette_resolver.zig");
    _ = @import("theme/render_data.zig");
    _ = @import("theme/terminal_colors.zig");
    _ = @import("wire.zig");
    _ = @import("appearance.zig");
}
