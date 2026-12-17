const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const system_core = b.option(bool, "system-core", "Link the installed libpearl-1 core instead of building it in-tree") orelse false;
    const test_hooks = b.option(bool, "test-hooks", "Enable test-only theme fixtures") orelse false;
    const community = b.option(bool, "community-theme-repository", "Include the default community repository") orelse true;
    const bindings = b.dependency("gobject", .{ .target = target, .optimize = optimize });
    const Translator = @import("translate_c").Translator;
    const translate_c = b.dependency("translate_c", .{});
    const libc = Translator.init(translate_c, .{ .name = "pearl_libc", .c_source_file = b.path("bindings/c/libc.h"), .target = target, .optimize = optimize });
    const EngineCtx = struct {
        b: *std.Build,
        tc: *std.Build.Dependency,
        libc: *std.Build.Module,
        target: std.Build.ResolvedTarget,
        opt: std.builtin.OptimizeMode,
        fn add(self: @This(), m: *std.Build.Module, impl: bool, hooks: bool, comm: bool) void {
            const T = @import("translate_c").Translator;
            m.addImport("pearl_libc", self.libc);
            for ([_][2][]const u8{ .{ "libpng", "png" }, .{ "libarchive", "archive" }, .{ "libcurl", "curl" } }) |entry| {
                const name = std.fmt.allocPrint(self.b.allocator, "pearl_{s}", .{entry[1]}) catch @panic("OOM");
                const header = std.fmt.allocPrint(self.b.allocator, "bindings/c/{s}.h", .{entry[1]}) catch @panic("OOM");
                const translated = T.init(self.tc, .{ .name = name, .c_source_file = self.b.path(header), .target = self.target, .optimize = self.opt, .link_system_libs = &.{.{ .name = entry[0] }} });
                m.addImport(name, translated.mod);
                m.linkSystemLibrary(entry[0], .{ .use_pkg_config = .yes });
            }
            m.linkSystemLibrary("glib-2.0", .{ .use_pkg_config = .yes });
            m.linkSystemLibrary("gio-2.0", .{ .use_pkg_config = .yes });
            const options = self.b.addOptions();
            options.addOption(bool, "engine_impl", impl);
            options.addOption(bool, "test_hooks", hooks);
            options.addOption(bool, "community_theme_repository", comm);
            m.addOptions("build_options", options);
        }
    };
    const engine_ctx = EngineCtx{ .b = b, .tc = translate_c, .libc = libc.mod, .target = target, .opt = optimize };
    const testing = b.addModule("libpearl_testing", .{
        .root_source_file = b.path("src/testing.zig"),
        .target = target,
        .optimize = optimize,
    });
    // Single ownership of pure contracts; importable by core and facades alike.
    const pure_module = b.addModule("libpearl_pure", .{
        .root_source_file = b.path("src/pure.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    pure_module.addImport("test_strings", testing);

    // ---- core: the prebuilt shared library (Tier 2-Z boundary) ----
    const core_module = b.createModule(.{
        .root_source_file = b.path("src/abi.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    core_module.addImport("test_strings", testing);
    core_module.addImport("libpearl_pure", pure_module);
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "giounix2", "glib2", "gobject2", "gdkpixbuf2", "pango1", "cairo1", "graphene1", "gsk4" }) |name| core_module.addImport(name, bindings.module(name));
    core_module.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    const resource_command = b.addSystemCommand(&.{"glib-compile-resources"});
    resource_command.addFileArg(b.path("resources/libpearl.gresource.xml"));
    resource_command.addArg("--sourcedir");
    resource_command.addDirectoryArg(b.path("resources"));
    resource_command.addArg("--target");
    const libpearl_resources = resource_command.addOutputFileArg("libpearl.gresource");
    // Without the dependency file, edits to the bundled files never rebuild the bundle.
    _ = resource_command.addPrefixedDepFileOutputArg("--dependency-file=", "libpearl.gresource.d");
    core_module.addAnonymousImport("libpearl_resources", .{ .root_source_file = libpearl_resources });
    const version = @import("build.zig.zon").version;
    const version_files = b.addWriteFiles();
    const libpearl_version = version_files.add("version.zig", b.fmt("pub const string = \"{s}\";\n", .{version}));
    core_module.addAnonymousImport("libpearl_version", .{ .root_source_file = libpearl_version });
    engine_ctx.add(core_module, true, test_hooks, community);
    const core = b.addLibrary(.{
        .name = "pearl-1",
        .root_module = core_module,
        .linkage = .dynamic,
        .version = .{ .major = 0, .minor = 1, .patch = 0 },
    });
    core.setVersionScript(b.path("abi/pearl-1.map"));
    b.installArtifact(core);
    // Dev linkage is static so in-tree binaries and tests are self-contained;
    // the dynamic core is what installs and what -Dsystem-core links against.
    const core_static = b.addLibrary(.{
        .name = "pearl-1-static",
        .root_module = core_module,
        .linkage = .static,
    });

    // ---- facade: the module consumers import ----
    const facade = b.addModule("libpearl", .{
        .root_source_file = b.path("src/facade.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "glib2", "gobject2" }) |name| facade.addImport(name, bindings.module(name));
    facade.addImport("libpearl_pure", pure_module);
    facade.addAnonymousImport("libpearl_version", .{ .root_source_file = libpearl_version });
    // The static core archive's C dependencies must be linked by consumers.
    for ([_][]const u8{ "libpng", "libarchive", "libcurl" }) |name| facade.linkSystemLibrary(name, .{ .use_pkg_config = .yes });
    facade.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    if (system_core) {
        facade.linkSystemLibrary("pearl-1", .{});
    } else {
        facade.addObjectFile(core_static.getEmittedBin());
    }

    // ---- pearl-themes: engine facade (engine_impl = false) ----
    const themes_module = b.addModule("pearl-themes", .{
        .root_source_file = b.path("src/themes_root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "giounix2", "glib2", "gobject2", "gdkpixbuf2", "pango1", "cairo1", "graphene1", "gsk4" }) |name| themes_module.addImport(name, bindings.module(name));
    themes_module.addImport("libpearl_pure", pure_module);
    themes_module.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    if (system_core) {
        themes_module.linkSystemLibrary("pearl-1", .{});
    } else {
        themes_module.addObjectFile(core_static.getEmittedBin());
    }
    themes_module.addAnonymousImport("libpearl_resources", .{ .root_source_file = libpearl_resources });
    themes_module.addAnonymousImport("libpearl_version", .{ .root_source_file = libpearl_version });
    engine_ctx.add(themes_module, false, test_hooks, community);

    // ---- engine tests run against the impl side ----
    const engine_test_module = b.createModule(.{
        .root_source_file = b.path("src/themes_root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "giounix2", "glib2", "gobject2", "gdkpixbuf2", "pango1", "cairo1", "graphene1", "gsk4" }) |name| engine_test_module.addImport(name, bindings.module(name));
    engine_test_module.addImport("libpearl_pure", pure_module);
    engine_test_module.linkSystemLibrary("gtk4", .{ .use_pkg_config = .yes });
    engine_test_module.addAnonymousImport("libpearl_resources", .{ .root_source_file = libpearl_resources });
    engine_test_module.addAnonymousImport("libpearl_version", .{ .root_source_file = libpearl_version });
    engine_ctx.add(engine_test_module, true, true, community);
    engine_test_module.addAnonymousImport("matugen_fixture", .{ .root_source_file = b.path("tests/fixtures/matugen-4.2.json") });
    engine_test_module.addImport("test_strings", testing);
    const engine_tests = b.addTest(.{ .root_module = engine_test_module });
    const engine_run = b.addRunArtifact(engine_tests);
    engine_run.setCwd(b.path("."));

    // ---- source-level tests (pure internals) + facade tests against core ----
    const source_module = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    source_module.addImport("test_strings", testing);
    source_module.addImport("libpearl_pure", pure_module);
    for ([_][]const u8{ "gtk4", "gdk4", "gio2", "giounix2", "glib2", "gobject2", "gdkpixbuf2", "pango1", "cairo1", "graphene1", "gsk4" }) |name| source_module.addImport(name, bindings.module(name));
    source_module.addAnonymousImport("libpearl_resources", .{ .root_source_file = libpearl_resources });
    source_module.addAnonymousImport("libpearl_version", .{ .root_source_file = libpearl_version });
    const source_tests = b.addTest(.{ .root_module = source_module });
    const facade_tests = b.addTest(.{ .root_module = facade });
    const pure_tests = b.addTest(.{ .root_module = pure_module });
    const test_step = b.step("test", "Run libpearl source and facade tests");
    test_step.dependOn(&b.addRunArtifact(pure_tests).step);
    test_step.dependOn(&b.addRunArtifact(source_tests).step);
    test_step.dependOn(&b.addRunArtifact(facade_tests).step);
    test_step.dependOn(&engine_run.step);

    // ---- ABI gate: exported symbols must match the frozen list ----
    const abi_check = b.addSystemCommand(&.{ "python3", "scripts/abi-check.py" });
    abi_check.addFileArg(core.getEmittedBin());
    b.step("abi-check", "Verify exported core symbols against abi/pearl-1.symbols").dependOn(&abi_check.step);
    test_step.dependOn(&abi_check.step);

    // ---- Tier 1 data: installed stylesheet + icons override the bundle ----
    b.installFile("resources/style.css", "share/libpearl/1/style.css");
    b.installFile("resources/layers/shelly.css", "share/libpearl/1/layers/shelly.css");
    const installed_version = version_files.add("version", b.fmt("{s}\n", .{version}));
    b.getInstallStep().dependOn(&b.addInstallFileWithDir(installed_version, .prefix, "share/libpearl/1/version").step);
    b.installDirectory(.{ .source_dir = b.path("resources/icons"), .install_dir = .prefix, .install_subdir = "share/libpearl/1/icons" });

    // ---- standalone demo ----
    const demo_module = b.addModule("libpearl_demo", .{ .root_source_file = b.path("src/demo.zig"), .target = target, .optimize = optimize, .link_libc = true });
    demo_module.addImport("pearl", facade);
    demo_module.addAnonymousImport("demo_widgets", .{ .root_source_file = b.path("resources/demo-widgets.ui") });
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
