//! Standalone libpearl demo: the component set and scoped stylesheet consumed
//! by a plain GTK4 application, with no Pearl shell or Aqueous dependency.
//! This is the adwaita-demo analogue and the library's living documentation.
const std = @import("std");
const gtk = @import("gtk4");
const gdk = @import("gdk4");
const gio = @import("gio2");
const pearl = @import("pearl");
const a = std.heap.c_allocator;

const Demo = struct {
    app: *gtk.Application,

    fn activate(_: *gio.Application, self: *Demo) callconv(.c) void {
        const win = gtk.ApplicationWindow.new(self.app).as(gtk.Window);
        win.setTitle("libpearl demo");
        win.setDefaultSize(760, 680);
        const widget = win.as(gtk.Widget);
        widget.addCssClass("pearl-root");
        widget.addCssClass("pearl-dark");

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
        win.setChild(scroll.as(gtk.Widget));
        win.present();
    }
};

pub fn main() void {
    gtk.init();
    pearl.init();
    const display = gdk.Display.getDefault() orelse return;
    gtk.IconTheme.getForDisplay(display).addResourcePath("/org/libpearl/icons");
    const css = gtk.CssProvider.new();
    defer css.unref();
    if (gio.resourcesLookupData("/org/libpearl/style.css", .{}, null)) |resource| {
        defer resource.unref();
        var n: usize = 0;
        const raw = resource.getData(&n).?;
        const sheet = pearl.theme.scopedCss(a, @as([*]const u8, @ptrCast(raw))[0..n], "pearl-dark", pearl.theme.dark) catch return;
        defer a.free(sheet);
        css.loadFromString(sheet);
        gtk.StyleContext.addProviderForDisplay(display, css.as(gtk.StyleProvider), gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
    }
    const app = gtk.Application.new("org.libpearl.Demo", .{ .non_unique = true });
    defer app.unref();
    var demo: Demo = .{ .app = app };
    _ = gio.Application.signals.activate.connect(app.as(gio.Application), *Demo, Demo.activate, &demo, .{});
    _ = app.as(gio.Application).run(0, null);
}
