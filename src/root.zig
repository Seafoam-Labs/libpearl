//! Source-test root and legacy aggregate: pure contracts come from the facade
//! module (single ownership), widgets/Style/resources are core-owned.
const pearl = @import("libpearl_pure");
pub const util = pearl.util;
pub const safe_text = pearl.safe_text;
pub const theme = pearl.theme;
pub const style = pearl.style;
pub const palette_model = pearl.palette_model;
pub const palette_resolver = pearl.palette_resolver;
pub const render_data = pearl.render_data;
pub const package_model = pearl.package_model;
pub const terminal_colors = pearl.terminal_colors;
pub const asset_model = pearl.asset_model;
pub const progress = pearl.progress;
pub const selection = pearl.selection;
pub const wire = pearl.wire;
pub const appearance = pearl.appearance;
pub const widgets = @import("widgets.zig");
pub const Style = @import("style_manager.zig").Style;
pub const scope = @import("style_manager.zig").scope;
pub const init = @import("resources.zig").init;
pub const styleCss = @import("resources.zig").styleCss;
pub const dataDir = @import("resources.zig").dataDir;

test {
    _ = @import("libpearl_pure");
    _ = @import("widgets.zig");
    _ = @import("style_manager.zig");
    _ = @import("resources.zig");
}
