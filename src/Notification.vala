/*
 * Copyright 2020-2025 elementary, Inc. (https://elementary.io)
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

public class Notifications.Notification : Object {
    private const string OTHER_APP_ID = "gala-other";
    // The bubble shows the image at 40 pixels, up to 3 times that on a dense screen
    private const int MAX_IMAGE_SIZE = 120;

    public string app_name { get; construct; }
    public string app_icon { get; construct; }
    public string summary { get; construct set; }
    public string body { get; construct set; }
    public DesktopAppInfo? app_info { get; construct; }
    public HashTable<string, Variant> hints { get; construct; }

    public GLib.NotificationPriority priority { get; set; default = NORMAL; }

    public string app_id { get; private set; default = OTHER_APP_ID; }

    public GLib.Icon primary_icon { get; private set; }
    public GLib.Icon? badge_icon { get; set; default = null; }
    public MaskedImage? image { get; set; default = null; }

    public string default_action_name { get; set; }
    public Variant default_action_target { get; set; }

    public GenericArray<Button?> buttons { get; set; }

    private static Regex entity_regex;
    private static Regex tag_regex;

    public struct Button {
        string label;
        string action_name;
    }

    public Notification (string app_name, string app_icon, string summary, string body, DesktopAppInfo? app_info, HashTable<string, Variant> hints) {
        Object (
            app_name: app_name,
            app_icon: app_icon,
            summary: summary,
            body: body,
            app_info: app_info,
            hints: hints
        );
    }

    static construct {
        try {
            entity_regex = new Regex ("&(?!amp;|quot;|apos;|lt;|gt;|nbsp;|#39)");
            tag_regex = new Regex ("<(?!\\/?[biu]>)");
        } catch (Error e) {
            warning ("Invalid regex: %s", e.message);
        }
    }

    construct {
        if (app_info != null && app_info.get_boolean ("X-GNOME-UsesNotifications")) {
            var app_info_id = app_info.get_id ();
            if (app_info_id != null) {
                if (app_info_id.has_suffix (".desktop")) {
                    app_id = app_info_id.substring (0, app_info_id.length - ".desktop".length);
                } else {
                    app_id = app_info_id;
                }
            }
        }

        primary_icon = find_icon ();

        unowned Variant? variant = null;

        // GLib.Notification.set_icon ()
        if ((variant = hints.lookup ("image-path")) != null || (variant = hints.lookup ("image_path")) != null) {
            var image_path = variant.get_string ();

            // GLib.Notification also sends icon names via this hint
            if (Gtk.IconTheme.get_for_display (Gdk.Display.get_default ()).has_icon (image_path) && image_path != app_icon) {
                badge_icon = new ThemedIcon (image_path);
            } else if (image_path.has_prefix ("/") || image_path.has_prefix ("file://")) {
                try {
                    var path = image_path.has_prefix ("/") ? image_path : File.new_for_uri (image_path).get_path ();
                    image = new Notifications.MaskedImage (load_image (path));
                } catch (Error e) {
                    critical ("Unable to mask image: %s", e.message);
                }
            }
        }

        // Raw image data sent within a variant
        if ((variant = hints.lookup ("image-data")) != null || (variant = hints.lookup ("image_data")) != null || (variant = hints.lookup ("icon_data")) != null) {
            var pixbuf = image_data_variant_to_pixbuf (variant);
            if (pixbuf != null) {
                image = new Notifications.MaskedImage (shrink (pixbuf));
            }
        }

        // Always "" if sent by GLib.Notification
        if (app_name == "" && app_info != null) {
            app_name = app_info.get_display_name ();
        }

        /*Only summary is required by GLib.Notification, so try to set a title when body is empty*/
        if (body == "") {
            body = fix_markup (summary);
            summary = app_name;
        } else {
            body = fix_markup (body);
            summary = fix_markup (summary);
        }
    }

    // Decoded no larger than shown: senders attach whole photographs, and the shell waits while they are read
    private static Gdk.Pixbuf load_image (string path) throws Error {
        int width, height;
        if (Gdk.Pixbuf.get_file_info (path, out width, out height) != null
            && int.max (width, height) > MAX_IMAGE_SIZE) {
            return new Gdk.Pixbuf.from_file_at_scale (path, MAX_IMAGE_SIZE, MAX_IMAGE_SIZE, true);
        }

        return new Gdk.Pixbuf.from_file (path);
    }

    private static Gdk.Pixbuf shrink (Gdk.Pixbuf pixbuf) {
        var largest = int.max (pixbuf.width, pixbuf.height);
        if (largest <= MAX_IMAGE_SIZE) {
            return pixbuf;
        }

        return pixbuf.scale_simple (
            int.max (1, pixbuf.width * MAX_IMAGE_SIZE / largest),
            int.max (1, pixbuf.height * MAX_IMAGE_SIZE / largest),
            Gdk.InterpType.BILINEAR
        );
    }

    private GLib.Icon find_icon () {
        var icon_theme = Gtk.IconTheme.get_for_display (Gdk.Display.get_default ());

        var gicon = app_info?.get_icon ();
        // Always "" if sent by GLib.Notification
        if (app_icon == "" && gicon != null && icon_theme.has_gicon (gicon)) {
            return gicon;
        }

        if (app_icon.contains ("/")) {
            var file = File.new_for_uri (app_icon);
            if (file.query_exists ()) {
                return new FileIcon (file);
            }
        }

        // Icon name set directly, such as by Notify.Notification
        if (app_icon != "" && icon_theme.has_icon (app_icon)) {
            return new ThemedIcon (app_icon);
        }

        return new ThemedIcon ("com.oculusdesktop.notifications");
    }

    /**
     * Copied from gnome-shell, fixes the mess of markup that is sent to us
     */
    private string fix_markup (string markup) {
        var text = markup;

        try {
            text = entity_regex.replace (markup, markup.length, 0, "&amp;");
            text = tag_regex.replace (text, text.length, 0, "&lt;");
        } catch (Error e) {
            warning ("Invalid regex: %s", e.message);
        }

        return text;
    }

    private Gdk.Pixbuf? image_data_variant_to_pixbuf (Variant img) {
        if (img.get_type_string () != "(iiibiiay)") {
            warning ("Invalid type string: %s", img.get_type_string ());
            return null;
        }
        int width = img.get_child_value (0).get_int32 ();
        int height = img.get_child_value (1).get_int32 ();
        int rowstride = img.get_child_value (2).get_int32 ();
        bool has_alpha = img.get_child_value (3).get_boolean ();
        int bits_per_sample = img.get_child_value (4).get_int32 ();
        unowned uint8[] raw = (uint8[]) img.get_child_value (6).get_data ();

        // Build the pixbuf from the unowned buffer, and copy it to maintain our own instance.
        Gdk.Pixbuf pixbuf = new Gdk.Pixbuf.with_unowned_data (raw, Gdk.Colorspace.RGB,
            has_alpha, bits_per_sample, width, height, rowstride, null);
        return pixbuf.copy ();
    }
}
