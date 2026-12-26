/*
* Copyright 2019-2025 elementary, Inc. (https://elementary.io)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 3 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
*/

public class Notifications.Application : Gtk.Application {
    public static Settings settings = new Settings ("io.elementary.notifications");

    public Application () {
        Object (
            application_id: "com.oculusdesktop.notifications",
            flags: ApplicationFlags.IS_SERVICE | ApplicationFlags.ALLOW_REPLACEMENT
        );
    }

    protected override bool dbus_register (DBusConnection connection, string object_path) throws Error {
        try {
            new Notifications.Server (connection);
        } catch (Error e) {
            Error.prefix_literal (out e, "Registering notification server failed: ");
            throw e;
        }

        return base.dbus_register (connection, object_path);
    }

    protected override void startup () {
        base.startup ();

        // Before the first notification is handled
        Migration.run (settings.path, Migration.app_ids ());

        Granite.init ();

        // Only the Stained Glass themes define this colour; under any other theme the surfaces are as before
        var glass_fallback = new Gtk.CssProvider ();
        glass_fallback.load_from_string ("@define-color bubble_bg_color @base_color;");
        Gtk.StyleContext.add_provider_for_display (
            Gdk.Display.get_default (), glass_fallback, Gtk.STYLE_PROVIDER_PRIORITY_FALLBACK
        );

        unowned var context = CanberraGtk4.context_get ();
        context.change_props (
            Canberra.PROP_APPLICATION_NAME, "Notifications",
            Canberra.PROP_APPLICATION_ID, application_id,
            null
        );

        context.open ();

        var dbus_flags = BusNameOwnerFlags.DO_NOT_QUEUE | BusNameOwnerFlags.ALLOW_REPLACEMENT;
        if (ApplicationFlags.REPLACE in flags) {
            dbus_flags |= BusNameOwnerFlags.REPLACE;
        }

        Bus.own_name_on_connection (
            get_dbus_connection (),
            "org.freedesktop.Notifications",
            dbus_flags,
            () => hold (),
            (conn, name) => {
                critical ("Could not acquire bus: %s", name);
                name_lost ();
            }
        );
    }

    public static void play_sound (string sound_name) {
        Canberra.Proplist props;
        Canberra.Proplist.create (out props);

        props.sets (Canberra.PROP_CANBERRA_CACHE_CONTROL, "volatile");
        props.sets (Canberra.PROP_EVENT_ID, sound_name);

        CanberraGtk4.context_get ().play_full (0, props);
    }
}
