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
    b.step("test", "Run libpearl tests").dependOn(&b.addRunArtifact(tests).step);

    const demo_module = b.addModule("libpearl_demo", .{ .root_source_file = b.path("src/demo.zig"), .target = target, .optimize = optimize, .link_libc = true });
    demo_module.addImport("pearl", core);
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "glib2", "gobject2" }) |name| demo_module.addImport(name, bindings.module(name));
    demo_module.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    const demo = b.addExecutable(.{ .name = "libpearl-demo", .root_module = demo_module });
    b.installArtifact(demo);
    b.installFile("resources/org.libpearl.Demo.desktop", "share/applications/org.libpearl.Demo.desktop");
    b.installFile("resources/org.libpearl.Demo.metainfo.xml", "share/metainfo/org.libpearl.Demo.metainfo.xml");
    b.installFile("resources/org.libpearl.Demo.svg", "share/icons/hicolor/scalable/apps/org.libpearl.Demo.svg");
    const demo_run = b.addRunArtifact(demo);
    demo_run.addPassthruArgs();
    b.step("demo", "Run the standalone libpearl demo").dependOn(&demo_run.step);
}
