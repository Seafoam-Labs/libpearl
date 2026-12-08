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
}
