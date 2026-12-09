//! Root for the pearl-themes module and engine tests: keeps the module path
//! at src/ so engine files can reach core internals relatively.
pub const qt = @import("engine/qt.zig");
pub const matugen_profiles = @import("engine/matugen_profiles.zig");
pub const io = @import("engine/io.zig");
pub const publication = @import("engine/publication.zig");
pub const application_adapters = @import("engine/application_adapters.zig");
pub const package = @import("engine/package.zig");
pub const assets = @import("engine/assets.zig");
pub const archive_writer = @import("engine/archive_writer.zig");
pub const snapshots = @import("engine/snapshots.zig");
pub const material = @import("engine/material.zig");
pub const generator = @import("engine/generator.zig");
pub const install = @import("engine/install.zig");
pub const catalog = @import("engine/catalog.zig");
pub const palette_file = @import("engine/palette_file.zig");
pub const github = @import("engine/github.zig");
pub const repository = @import("engine/repository.zig");
pub const resolve = @import("engine/resolve.zig");
pub const publishing = @import("engine/publishing.zig");
pub const palette_runtime = @import("engine/palette_runtime.zig");
pub const asset_store = @import("engine/asset_store.zig");
pub const theme_provider = @import("engine/theme_provider.zig");
pub const discovery = @import("engine/discovery.zig");
pub const application_profiles = @import("engine/application_profiles.zig");
pub const vscode_theme = @import("engine/vscode_theme.zig");

test {
    _ = @import("engine/integrations.zig");
}
