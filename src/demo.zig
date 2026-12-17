//! Standalone libpearl demo: the component set and scoped stylesheet consumed
//! by a plain GTK4 application, with no Pearl shell or Aqueous dependency.
//! This is the adwaita-demo analogue and the library's living documentation.
const std = @import("std");
const gtk = @import("gtk4");
const gdk = @import("gdk4");
const gio = @import("gio2");
const gobject = @import("gobject2");
const pearl = @import("pearl");
const a = std.heap.c_allocator;

const Demo = struct {
    app: *gtk.Application,
    style: *pearl.Style,

    fn activate(_: *gio.Application, self: *Demo) callconv(.c) void {
        const win = gtk.ApplicationWindow.new(self.app).as(gtk.Window);
        win.setTitle("libpearl demo");
        win.setDefaultSize(1440, 900);
        const widget = win.as(gtk.Widget);
        if (!prefersDark()) self.style.setPalette("pearl-light", pearl.theme.light);
        self.style.apply(widget);

        // The widget gallery: standard GTK widgets in each state.
        const ui = @embedFile("demo_widgets");
        const builder = gtk.Builder.newFromString(ui, ui.len);
        defer builder.unref();
        const pages = gobject.ext.cast(gtk.Stack, builder.getObject("pages").?).?;
        win.setTitlebar(gobject.ext.cast(gtk.Widget, builder.getObject("titlebar").?).?);

        const body = pearl.widgets.column(16);
        body.as(gtk.Widget).setMarginTop(24);
        body.as(gtk.Widget).setMarginBottom(24);
        body.as(gtk.Widget).setMarginStart(24);
        body.as(gtk.Widget).setMarginEnd(24);

        const card = pearl.widgets.card();
        card.append(pearl.widgets.label("Components", "pearl-card-title").as(gtk.Widget));
        card.append(pearl.widgets.label("Cards, rows, tiles, pills and status share one scoped stylesheet.", "pearl-secondary").as(gtk.Widget));
        const pills = pearl.widgets.row(8);
        pills.append(pearl.widgets.pill("Dark", true).as(gtk.Widget));
        pills.append(pearl.widgets.pill("Light", false).as(gtk.Widget));
        pills.append(pearl.widgets.pill("Compact", false).as(gtk.Widget));
        card.append(pills.as(gtk.Widget));
        body.append(card.as(gtk.Widget));

        const tiles = pearl.widgets.flow(3);
        const network = pearl.widgets.tile("pearl-network-wireless-symbolic", pearl.widgets.label("Network", null), pearl.widgets.label("Connected", "pearl-secondary"), true);
        tiles.insert(network.button.as(gtk.Widget), -1);
        const bluetooth = pearl.widgets.tile("pearl-bluetooth-active-symbolic", pearl.widgets.label("Bluetooth", null), pearl.widgets.label("On", "pearl-secondary"), false);
        tiles.insert(bluetooth.button.as(gtk.Widget), -1);
        body.append(tiles.as(gtk.Widget));

        const volume = pearl.widgets.slider(pearl.widgets.label("Volume", null), "pearl-audio-volume-high-symbolic", 60);
        body.append(volume.box.as(gtk.Widget));

        body.append(pearl.widgets.status(.empty, pearl.widgets.label("All systems normal", null), pearl.widgets.label("Nothing needs attention.", "pearl-secondary")).as(gtk.Widget));

        const scroll = gtk.ScrolledWindow.new();
        scroll.setChild(pearl.widgets.clamp(680, body.as(gtk.Widget)));
        _ = pages.addTitled(scroll.as(gtk.Widget), "components", "Components");
        const gallery = gtk.ScrolledWindow.new();
        gallery.setChild(gobject.ext.cast(gtk.Widget, builder.getObject("widgets").?).?);
        _ = pages.addTitled(gallery.as(gtk.Widget), "widgets", "Widgets");
        gobject.ext.cast(gtk.ListBox, builder.getObject("list").?).?.selectRow(gobject.ext.cast(gtk.ListBoxRow, builder.getObject("selected_row").?));
        // LIBPEARL_DEMO_PAGE=widgets opens the gallery, for screenshots.
        if (std.c.getenv("LIBPEARL_DEMO_PAGE")) |page| pages.setVisibleChildName(page);
        win.setChild(pages.as(gtk.Widget));
        win.present();
    }

    /// Follows the desktop's dark preference, as GTK reports it.
    fn prefersDark() bool {
        const settings = gtk.Settings.getDefault() orelse return true;
        var value = std.mem.zeroes(gobject.Value);
        _ = value.init(gobject.typeFromName("gboolean"));
        defer value.unset();
        settings.as(gobject.Object).getProperty("gtk-application-prefer-dark-theme", &value);
        return value.getBoolean() != 0;
    }
};

pub fn main() void {
    gtk.init();
    pearl.init();
    const display = gdk.Display.getDefault() orelse return;
    var style = pearl.Style.init(display);
    defer style.deinit();
    const app = gtk.Application.new("org.libpearl.Demo", .{ .non_unique = true });
    defer app.unref();
    var demo: Demo = .{ .app = app, .style = &style };
    _ = gio.Application.signals.activate.connect(app.as(gio.Application), *Demo, Demo.activate, &demo, .{});
    _ = app.as(gio.Application).run(0, null);
}
