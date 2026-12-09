const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const bindings = b.dependency("gobject", .{ .target = target, .optimize = optimize });
    const libpearl = b.dependency("libpearl", .{ .target = target, .optimize = optimize });
    const engine = b.addModule("pearl-themes", .{ .root_source_file = b.path("src/integrations.zig"), .target = target, .optimize = optimize, .link_libc = true });
    engine.addImport("libpearl", libpearl.module("libpearl"));
    for ([_][]const u8{ "gio2", "glib2", "gobject2" }) |name| engine.addImport(name, bindings.module(name));
    engine.linkSystemLibrary("glib-2.0", .{ .use_pkg_config = .yes });
    engine.linkSystemLibrary("gio-2.0", .{ .use_pkg_config = .yes });
    const Translator = @import("translate_c").Translator;
    const translate_c = b.dependency("translate_c", .{});
    const libc = Translator.init(translate_c, .{ .name = "pearl_libc", .c_source_file = b.path("bindings/c/libc.h"), .target = target, .optimize = optimize });
    engine.addImport("pearl_libc", libc.mod);
    for ([_][2][]const u8{ .{ "libpng", "png" }, .{ "libarchive", "archive" }, .{ "libcurl", "curl" } }) |entry| {
        const translated = Translator.init(translate_c, .{ .name = b.fmt("pearl_{s}", .{entry[1]}), .c_source_file = b.path(b.fmt("bindings/c/{s}.h", .{entry[1]})), .target = target, .optimize = optimize, .link_system_libs = &.{.{ .name = entry[0] }} });
        engine.addImport(b.fmt("pearl_{s}", .{entry[1]}), translated.mod);
        engine.linkSystemLibrary(entry[0], .{ .use_pkg_config = .yes });
    }
    const options = b.addOptions();
    options.addOption(bool, "test_hooks", b.option(bool, "test-hooks", "Enable test-only theme fixtures") orelse false);
    options.addOption(bool, "community_theme_repository", b.option(bool, "community-theme-repository", "Include the default community repository") orelse true);
    engine.addOptions("build_options", options);
    const tests = b.addTest(.{ .root_module = engine });
    tests.root_module.addAnonymousImport("matugen_fixture", .{ .root_source_file = b.path("tests/fixtures/matugen-4.2.json") });
    b.step("test", "Run pearl-themes tests").dependOn(&b.addRunArtifact(tests).step);
}
