const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const bindings = b.dependency("gobject", .{ .target = target, .optimize = optimize });
    const testing = b.addModule("libpearl_testing", .{
        .root_source_file = b.path("src/testing.zig"),
        .target = target,
        .optimize = optimize,
    });
    const core = b.addModule("libpearl", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    core.addImport("test_strings", testing);
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "giounix2", "glib2", "gobject2", "gdkpixbuf2", "pango1", "cairo1", "graphene1", "gsk4" }) |name| core.addImport(name, bindings.module(name));
    core.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    const resource_command = b.addSystemCommand(&.{"glib-compile-resources"});
    resource_command.addFileArg(b.path("resources/libpearl.gresource.xml"));
    resource_command.addArg("--sourcedir");
    resource_command.addDirectoryArg(b.path("resources"));
    resource_command.addArg("--target");
    const libpearl_resources = resource_command.addOutputFileArg("libpearl.gresource");
    core.addAnonymousImport("libpearl_resources", .{ .root_source_file = libpearl_resources });
    const tests = b.addTest(.{ .root_module = core });
    const integrations = b.addModule("libpearl-integrations", .{ .root_source_file = b.path("src/integrations.zig"), .target = target, .optimize = optimize, .link_libc = true });
    integrations.addImport("libpearl", core);
    for ([_][]const u8{ "gio2", "glib2", "gobject2" }) |name| integrations.addImport(name, bindings.module(name));
    integrations.linkSystemLibrary("glib-2.0", .{ .use_pkg_config = .yes });
    integrations.linkSystemLibrary("gio-2.0", .{ .use_pkg_config = .yes });
    const Translator = @import("translate_c").Translator;
    const translate_c = b.dependency("translate_c", .{});
    const libc = Translator.init(translate_c, .{ .name = "pearl_libc", .c_source_file = b.path("bindings/c/libc.h"), .target = target, .optimize = optimize });
    integrations.addImport("pearl_libc", libc.mod);
    for ([_][2][]const u8{ .{ "libpng", "png" }, .{ "libarchive", "archive" }, .{ "libcurl", "curl" } }) |entry| {
        const translated = Translator.init(translate_c, .{ .name = b.fmt("pearl_{s}", .{entry[1]}), .c_source_file = b.path(b.fmt("bindings/c/{s}.h", .{entry[1]})), .target = target, .optimize = optimize, .link_system_libs = &.{.{ .name = entry[0] }} });
        integrations.addImport(b.fmt("pearl_{s}", .{entry[1]}), translated.mod);
        integrations.linkSystemLibrary(entry[0], .{ .use_pkg_config = .yes });
    }
    const integrations_tests = b.addTest(.{ .root_module = integrations });
    const integrations_options = b.addOptions();
    integrations_options.addOption(bool, "test_hooks", b.option(bool, "test-hooks", "Enable test-only theme fixtures") orelse false);
    integrations_options.addOption(bool, "community_theme_repository", b.option(bool, "community-theme-repository", "Include the default community repository") orelse true);
    integrations.addOptions("build_options", integrations_options);
    const test_step = b.step("test", "Run libpearl tests");
    test_step.dependOn(&b.addRunArtifact(tests).step);
    test_step.dependOn(&b.addRunArtifact(integrations_tests).step);

    const demo_module = b.addModule("libpearl_demo", .{ .root_source_file = b.path("src/demo.zig"), .target = target, .optimize = optimize, .link_libc = true });
    demo_module.addImport("pearl", core);
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "glib2", "gobject2" }) |name| demo_module.addImport(name, bindings.module(name));
    demo_module.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    const demo = b.addExecutable(.{ .name = "libpearl-demo", .root_module = demo_module });
    b.installArtifact(demo);
    b.installFile("resources/org.libpearl.Demo.desktop", "share/applications/org.libpearl.Demo.desktop");
    const demo_run = b.addRunArtifact(demo);
    demo_run.addPassthruArgs();
    b.step("demo", "Run the standalone libpearl demo").dependOn(&demo_run.step);
}
