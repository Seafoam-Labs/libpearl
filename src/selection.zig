//! Shared appearance selection enums. The shell's preferences.Theme and
//! Preferences embed these so the committed Snapshot and the preference
//! document use identical types (breaking the former preferences <-> theme
//! coupling for the appearance contract).
pub const Mode = enum { static, dynamic, gtk, package };
pub const Variant = enum { dark, light };
pub const Density = enum { normal, compact };
