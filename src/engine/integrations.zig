//! libpearl-integrations: desktop-generic theme package machinery and
//! application-profile policy. No Pearl shell IPC or session knowledge.
pub const qt = @import("qt.zig");
pub const matugen_profiles = @import("matugen_profiles.zig");
pub const io = @import("io.zig");
pub const publication = @import("publication.zig");
pub const application_adapters = @import("application_adapters.zig");
pub const package = @import("package.zig");
pub const assets = @import("assets.zig");
pub const archive_writer = @import("archive_writer.zig");
pub const snapshots = @import("snapshots.zig");
pub const material = @import("material.zig");
pub const generator = @import("generator.zig");
pub const install = @import("install.zig");
pub const catalog = @import("catalog.zig");
pub const palette_file = @import("palette_file.zig");
pub const github = @import("github.zig");
pub const repository = @import("repository.zig");
pub const resolve = @import("resolve.zig");
pub const publishing = @import("publishing.zig");
pub const palette_runtime = @import("palette_runtime.zig");
pub const asset_store = @import("asset_store.zig");
pub const theme_provider = @import("theme_provider.zig");
pub const discovery = @import("discovery.zig");
pub const application_profiles = @import("application_profiles.zig");
pub const vscode_theme = @import("vscode_theme.zig");

test {
    _ = @import("qt.zig");
    _ = @import("matugen_profiles.zig");
    _ = @import("publication.zig");
    _ = @import("application_adapters.zig");
    _ = @import("package.zig");
    _ = @import("assets.zig");
    _ = @import("archive_writer.zig");
    _ = @import("snapshots.zig");
    _ = @import("material.zig");
    _ = @import("install.zig");
    _ = @import("catalog.zig");
    _ = @import("palette_file.zig");
    _ = @import("github.zig");
    _ = @import("repository.zig");
    _ = @import("resolve.zig");
    _ = @import("publishing.zig");
    _ = @import("palette_runtime.zig");
    _ = @import("asset_store.zig");
    _ = @import("theme_provider.zig");
    _ = @import("discovery.zig");
    _ = @import("application_profiles.zig");
    _ = @import("vscode_theme.zig");
    _ = @import("dispatch.zig");
}
