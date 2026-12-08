//! Shared appearance selection contract. The shell's preferences.Theme and
//! Preferences embed these so the committed Snapshot, the preference document
//! and the integrations tier use identical types (no shell coupling).
pub const Mode = enum { static, dynamic, gtk, package };
pub const Variant = enum { dark, light };
pub const Density = enum { normal, compact };

pub const Scheme = enum { content, expressive, fidelity, fruit_salad, monochrome, neutral, rainbow, tonal_spot, vibrant, smart };

pub const Theme = struct {
    mode: Mode = .static,
    package_id: []const u8 = "",
    palette_id: []const u8 = "",
    style_id: []const u8 = "",
    catalog_revision: []const u8 = "",
    snapshot_digest: []const u8 = "",
    variant: Variant = .dark,
    seed: []const u8 = "#6750a4",
    source: enum { seed, wallpaper } = .seed,
    scheme: Scheme = .tonal_spot,
    // Empty follows GTK settings, including GTK_THEME and user gtk.css.
    gtk_name: []const u8 = "",
    sync_borders: bool = false,
};

pub fn matugenScheme(s: Scheme) [:0]const u8 {
    return switch (s) {
        .content => "scheme-content",
        .expressive => "scheme-expressive",
        .fidelity => "scheme-fidelity",
        .fruit_salad => "scheme-fruit-salad",
        .monochrome => "scheme-monochrome",
        .neutral => "scheme-neutral",
        .rainbow => "scheme-rainbow",
        .tonal_spot => "scheme-tonal-spot",
        .vibrant => "scheme-vibrant",
        .smart => "scheme-smart",
    };
}
