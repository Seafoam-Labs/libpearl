//! libpearl core: the Pearl theming engine (palettes, style tokens, the bounded
//! component CSS grammar and the theme-package contract). Pure Zig + std; no
//! GTK, shell configuration or compositor dependency. Widgets, the Style
//! manager and the appearance client are added in later phases.
pub const util = @import("util.zig");
pub const safe_text = @import("safe_text.zig");
const gio = @import("gio2");
const glib = @import("glib2");

var initialized = false;

/// Register the library GResource bundle (component stylesheet, and later the
/// icon set) once per process. Idempotent. Call before looking up any
/// `/org/libpearl` resource.
pub fn init() void {
    if (initialized) return;
    initialized = true;
    const raw = @embedFile("libpearl_resources");
    const bytes = glib.Bytes.newStatic(raw.ptr, raw.len);
    defer bytes.unref();
    const resource = gio.Resource.newFromData(bytes, null) orelse return;
    gio.resourcesRegister(resource);
}
pub const theme = @import("theme/theme.zig");
pub const style = @import("theme/style.zig");
pub const palette_model = @import("theme/palette_model.zig");
pub const palette_resolver = @import("theme/palette_resolver.zig");
pub const render_data = @import("theme/render_data.zig");
pub const package_model = @import("theme/package_model.zig");
pub const terminal_colors = @import("theme/terminal_colors.zig");
pub const asset_model = @import("theme/asset_model.zig");
pub const progress = @import("theme/progress.zig");
pub const widgets = @import("widgets.zig");
pub const selection = @import("selection.zig");
pub const wire = @import("wire.zig");
pub const appearance = @import("appearance.zig");
pub const Style = @import("style_manager.zig").Style;
pub const scope = @import("style_manager.zig").scope;

test {
    _ = @import("util.zig");
    _ = @import("safe_text.zig");
    _ = @import("theme/theme.zig");
    _ = @import("theme/style.zig");
    _ = @import("theme/package_model.zig");
    _ = @import("theme/palette_model.zig");
    _ = @import("theme/palette_resolver.zig");
    _ = @import("theme/render_data.zig");
    _ = @import("theme/terminal_colors.zig");
    _ = @import("widgets.zig");
    _ = @import("wire.zig");
    _ = @import("appearance.zig");
}
