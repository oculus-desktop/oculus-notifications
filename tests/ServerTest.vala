/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop
 */

/* The notification server driven over a GTestDBus bus of the test's own, as apps drive it, with its bubbles read back
 * from the widgets. meson runs it with settings kept in memory. */

[CCode (cname = "g_assert_cmpint", cheader_filename = "glib.h")]
extern void assert_cmpint64 (int64 n1, CompareOperator cmp, int64 n2);

private const string PATH = "/org/freedesktop/Notifications";
private const string IFACE = "org.freedesktop.Notifications";

private delegate bool Condition ();

private TestDBus test_bus;
private DBusConnection? bus;
private string[] signals;

private void wait_for (Condition condition) {
    var deadline = get_monotonic_time () + 10 * TimeSpan.SECOND;
    while (!condition ()) {
        assert_cmpint64 (get_monotonic_time (), CompareOperator.LT, deadline);
        if (!MainContext.default ().iteration (false)) {
            Thread.usleep (1000);
        }
    }
}

private Variant? call (string method, Variant? args, out Error? failure = null) {
    Variant? reply = null;
    Error? error = null;
    var done = false;
    bus.call.begin (bus.unique_name, PATH, IFACE, method, args, null, DBusCallFlags.NONE, -1, null, (obj, res) => {
        try {
            reply = bus.call.end (res);
        } catch (Error e) {
            error = e;
        }
        done = true;
    });
    wait_for (() => done);
    failure = error;
    return reply;
}

private Variant arguments (string summary, string body, string[] actions, HashTable<string, Variant> hints,
                           uint32 replaces = 0, string app_icon = "") {
    var builder = new VariantBuilder (new VariantType ("a{sv}"));
    hints.foreach ((key, value) => builder.add ("{sv}", key, value));
    return new Variant ("(susss@as@a{sv}i)", "Test App", replaces, app_icon, summary, body,
        new Variant.strv (actions), builder.end (), -1);
}

private HashTable<string, Variant> no_hints () {
    return new HashTable<string, Variant> (str_hash, str_equal);
}

private uint32 notify (string summary, string body = "Body", string[] actions = {},
                       HashTable<string, Variant>? hints = null, uint32 replaces = 0) {
    var reply = call ("Notify", arguments (summary, body, actions, hints ?? no_hints (), replaces));
    assert_nonnull (reply);
    return reply.get_child_value (0).get_uint32 ();
}

private T[] find_all<T> (Gtk.Widget widget) {
    T[] found = {};
    if (widget.get_type ().is_a (typeof (T))) {
        found += (T) widget;
    }

    for (var child = widget.get_first_child (); child != null; child = child.get_next_sibling ()) {
        foreach (var match in find_all<T> (child)) {
            found += match;
        }
    }

    return found;
}

private Gtk.Label? find_label (Gtk.Widget widget, string text) {
    foreach (unowned var label in find_all<Gtk.Label> (widget)) {
        if (label.label == text) {
            return label;
        }
    }

    return null;
}

private Gtk.Button? find_button (Gtk.Widget widget, string text) {
    foreach (unowned var button in find_all<Gtk.Button> (widget)) {
        if (button.label == text) {
            return button;
        }
    }

    return null;
}

/* The visible window showing this text */
private Gtk.Window? window_with (string text) {
    foreach (unowned var window in Gtk.Window.list_toplevels ()) {
        if (window.visible && find_label ((Gtk.Widget) window, text) != null) {
            return (Gtk.Window) window;
        }
    }

    return null;
}

/* Each case has a connection and a server of its own, so no bubble, id or signal is left from the one before */
private void server_up (void* fixture) {
    signals = {};
    try {
        bus = new DBusConnection.for_address_sync (test_bus.get_bus_address (),
            DBusConnectionFlags.AUTHENTICATION_CLIENT | DBusConnectionFlags.MESSAGE_BUS_CONNECTION);
        bus.exit_on_close = false;
        new Notifications.Server (bus).ref ();
    } catch (Error e) {
        error (e.message);
    }

    bus.signal_subscribe (null, IFACE, null, PATH, null, DBusSignalFlags.NONE, (c, sender, path, iface, name, values) => {
        if (name == "NotificationClosed") {
            signals += "%s %u %u".printf (name, values.get_child_value (0).get_uint32 (),
                values.get_child_value (1).get_uint32 ());
        } else if (name == "ActionInvoked") {
            signals += "%s %u %s".printf (name, values.get_child_value (0).get_uint32 (),
                values.get_child_value (1).get_string ());
        }
    });
}

private void server_down (void* fixture) {
    /* GLib also calls this for a case that a filtered run leaves out, which was never set up */
    if (bus == null) {
        return;
    }

    foreach (var window in Gtk.Window.list_toplevels ()) {
        ((Gtk.Window) window).close ();
    }

    var settings = Notifications.Application.settings;
    settings.reset ("do-not-disturb");
    var app = new Settings.with_path ("io.elementary.notifications.applications",
        settings.path + "applications/gala-other/");
    app.reset ("remember");
    app.reset ("bubbles");

    try {
        bus.close_sync ();
    } catch (Error e) {
        error (e.message);
    }
    bus = null;
}

private void test_server_information () {
    var capabilities = call ("GetCapabilities", null).get_child_value (0).dup_strv ();
    assert_true ("body-markup" in capabilities);
    assert_true ("actions" in capabilities);

    var info = call ("GetServerInformation", null);
    assert_cmpstr (info.get_child_value (0).get_string (), CompareOperator.EQ, "com.oculusdesktop.notifications");
    assert_cmpstr (info.get_child_value (3).get_string (), CompareOperator.EQ, "1.3");
}

private void test_bubble_text () {
    var first = notify ("Fish & <chips>", "a < b & <b>bold</b>");
    var second = notify ("Only a summary", "");
    assert_cmpuint (second, CompareOperator.EQ, first + 1);

    var window = window_with ("Fish &amp; &lt;chips>");
    assert_nonnull (window);
    assert_nonnull (find_label (window, "a &lt; b &amp; <b>bold</b>"));

    /* Without a body the app's name heads the bubble */
    var other = window_with ("Only a summary");
    assert_nonnull (other);
    assert_nonnull (find_label (other, "Test App"));

    notify ("Lines", "one\n  two \n  three");
    var lines = find_label (window_with ("Lines"), "one\ntwo three");
    assert_nonnull (lines);
    assert_cmpint (lines.lines, CompareOperator.EQ, 1);
}

private void test_replace_and_close () {
    var id = notify ("Downloading", "10%");
    assert_cmpuint (notify ("Downloaded", "100%", {}, null, id), CompareOperator.EQ, id);
    assert_nonnull (window_with ("Downloaded"));

    // However often it is replaced, the bubble holds no more than what it shows and what slides away
    for (int i = 0; i < 20; i++) {
        notify ("Downloaded", "%d files".printf (i), {}, null, id);
    }
    var stack = find_all<Gtk.Stack> (window_with ("Downloaded"))[0];
    var held = 0;
    for (var child = stack.get_first_child (); child != null; child = child.get_next_sibling ()) {
        held++;
    }
    assert_cmpint (held, CompareOperator.LE, 2);

    Error? failure;
    call ("CloseNotification", new Variant ("(u)", id), out failure);
    assert_no_error (failure);
    wait_for (() => "NotificationClosed %u 3".printf (id) in signals);
    assert_null (window_with ("Downloaded"));

    /* The specification wants an error for an id that names no notification, closed ones included */
    call ("CloseNotification", new Variant ("(u)", id), out failure);
    assert_true (failure != null);
    call ("CloseNotification", new Variant ("(u)", id + 1000), out failure);
    assert_true (failure != null);
}

private void test_actions () {
    var id = notify ("Call", "Alice", { "default", "Open", "answer", " Answer ", "mute", "  ", "", "Nothing" });
    var window = window_with ("Call");
    /* The default action is the bubble itself, and an action without a label gets no button */
    assert_null (find_button (window, "Open"));
    assert_null (find_button (window, "Nothing"));

    Test.expect_message (null, LogLevelFlags.LEVEL_WARNING, "*sent without a label*");
    notify ("Unlabelled", "x", { "mute", "" });
    Test.assert_expected_messages ();

    find_button (window, "Answer").clicked ();
    wait_for (() => "ActionInvoked %u answer".printf (id) in signals);
    assert_null (window_with ("Call"));

    var other = notify ("Mail", "From Bob", { "default", "Open" });
    var bubble = (Gtk.Widget) window_with ("Mail");
    var controllers = bubble.observe_controllers ();
    for (uint i = 0; i < controllers.get_n_items (); i++) {
        var click = controllers.get_item (i) as Gtk.GestureClick;
        if (click != null && click.propagation_phase == BUBBLE) {
            click.released (1, 0, 0);
        }
    }
    wait_for (() => "ActionInvoked %u default".printf (other) in signals);
}

/* The actions the server exports, as an application asks for them */
private string[] exported_actions () {
    Variant? reply = null;
    var done = false;
    bus.call.begin (bus.unique_name, PATH, "org.gtk.Actions", "List", null, null, DBusCallFlags.NONE, -1, null,
        (obj, res) => {
            try {
                reply = bus.call.end (res);
            } catch (Error e) {
                assert_no_error (e);
            }
            done = true;
        });
    wait_for (() => done);
    return reply.get_child_value (0).dup_strv ();
}

/* Closing 1 takes only its own actions, not those of 10, 11 and so on */
private void test_close_keeps_other_actions () {
    uint32[] ids = {};
    for (var i = 0; i < 11; i++) {
        ids += notify ("Call %d".printf (i), "Ringing", { "answer", "Answer" });
    }
    assert_cmpuint (ids[0], CompareOperator.EQ, 1);
    assert_cmpuint (ids[9], CompareOperator.EQ, 10);

    Error? failure;
    call ("CloseNotification", new Variant ("(u)", ids[0]), out failure);
    assert_no_error (failure);

    var actions = exported_actions ();
    assert_false ("1.answer" in actions);
    assert_true ("10.answer" in actions);
    assert_true ("11.answer" in actions);
    assert_true ("2.answer" in actions);
    assert_true ("close" in actions);
}

private void test_dismiss_button () {
    var id = notify ("Dismiss me");
    var window = window_with ("Dismiss me");
    foreach (unowned var button in find_all<Gtk.Button> (window)) {
        if (button.icon_name == "window-close-symbolic") {
            button.clicked ();
        }
    }
    wait_for (() => "NotificationClosed %u 2".printf (id) in signals);
}

private void test_expiry () {
    var settings = new Settings.with_path ("io.elementary.notifications.applications",
        Notifications.Application.settings.path + "applications/gala-other/");

    settings.set_boolean ("remember", true);
    var kept = notify ("Remembered");
    var urgent_hints = no_hints ();
    urgent_hints["urgency"] = new Variant.byte (2);
    notify ("Urgent", "Stays", {}, urgent_hints);
    wait_for (() => window_with ("Remembered") == null);
    /* Remembered ones stay in the notification centre, so nobody is told they closed */
    assert_false ("NotificationClosed %u 1".printf (kept) in signals);
    /* Urgent ones don't expire at all */
    var urgent = window_with ("Urgent");
    assert_nonnull (urgent);
    assert_true (find_label (urgent, "Urgent").has_css_class (Granite.CssClass.ERROR));

    settings.set_boolean ("remember", false);
    var forgotten = notify ("Forgotten");
    wait_for (() => "NotificationClosed %u 1".printf (forgotten) in signals);
}

private void test_quiet () {
    var settings = Notifications.Application.settings;
    settings.set_boolean ("do-not-disturb", true);
    notify ("Disturbing");
    assert_null (window_with ("Disturbing"));

    var urgent = no_hints ();
    urgent["urgency"] = new Variant.byte (2);
    notify ("Fire", "Leave now", {}, urgent);
    assert_nonnull (window_with ("Fire"));
    settings.set_boolean ("do-not-disturb", false);

    var app = new Settings.with_path ("io.elementary.notifications.applications",
        settings.path + "applications/gala-other/");
    app.set_boolean ("bubbles", false);
    notify ("No bubbles for this app");
    assert_null (window_with ("No bubbles for this app"));
}

private void test_blocked_power_warning () {
    var hints = no_hints ();
    hints["desktop-entry"] = "gnome-power-panel";
    hints["urgency"] = new Variant.byte (2);
    var builder = new VariantBuilder (new VariantType ("a{sv}"));
    hints.foreach ((key, value) => builder.add ("{sv}", key, value));

    Error? failure;
    call ("Notify", new Variant ("(susss@as@a{sv}i)", "Power", 0, "", "Suspending soon", "Inactivity",
        new Variant.strv ({}), builder.end (), 0), out failure);
    assert_true (failure != null);
    assert_true ("Notification Blocked" in failure.message);
    assert_null (window_with ("Suspending soon"));
}

private void test_volume_confirmation () {
    var hints = no_hints ();
    hints["x-canonical-private-synchronous"] = "indicator-sound";
    hints["value"] = new Variant.int32 (40);
    call ("Notify", arguments ("", "", {}, hints, 0, "audio-volume-low-symbolic"));

    Gtk.Window? confirmation = null;
    foreach (unowned var window in Gtk.Window.list_toplevels ()) {
        if (window.visible && ((Gtk.Widget) window).has_css_class ("confirmation")) {
            confirmation = (Gtk.Window) window;
        }
    }
    assert_nonnull (confirmation);
    var progress = find_all<Gtk.ProgressBar> (confirmation)[0];
    var stack = (Gtk.Stack) find_all<Gtk.ProgressBar> (confirmation)[0].parent.get_first_child ();
    assert_cmpfloat (progress.fraction, CompareOperator.EQ, 0.4);
    assert_cmpstr (stack.visible_child_name, CompareOperator.EQ, "symbol");
    var symbol = find_all<Notifications.Symbol> (confirmation)[0];
    assert_cmpstr (symbol.state, CompareOperator.EQ, "low");

    /* The same window follows the next change, clamped to what a bar can show */
    hints["value"] = new Variant.int32 (250);
    call ("Notify", arguments ("", "", {}, hints, 0, "audio-volume-muted-symbolic"));
    assert_cmpfloat (progress.fraction, CompareOperator.EQ, 1.0);
    assert_cmpstr (symbol.state, CompareOperator.EQ, Notifications.SymbolState.DISABLED);

    call ("Notify", arguments ("", "", {}, hints, 0, "display-brightness-symbolic"));
    assert_cmpstr (stack.visible_child_name, CompareOperator.EQ, "image");
}

private void test_images () {
    var pixels = new VariantBuilder (new VariantType ("ay"));
    for (int i = 0; i < 2 * 2 * 4; i++) {
        pixels.add ("y", (uchar) 128);
    }
    var data = new Variant ("(iiibii@ay)", 2, 2, 8, true, 8, 4, pixels.end ());
    var hints = no_hints ();
    hints["image-data"] = data;
    notify ("Raw image", "x", {}, hints);
    var window = window_with ("Raw image");
    var masked = find_all<Notifications.MaskedImage> (window);
    assert_cmpint (masked.length, CompareOperator.EQ, 1);
    assert_cmpint (masked[0].pixbuf.width, CompareOperator.EQ, 2);

    string path;
    try {
        path = Path.build_filename (DirUtils.make_tmp ("notification-XXXXXX"), "image.png");
    } catch (Error e) {
        error (e.message);
    }
    try {
        var pixbuf = new Gdk.Pixbuf (RGB, false, 8, 3, 3);
        pixbuf.fill (0);
        pixbuf.save (path, "png");
    } catch (Error e) {
        error (e.message);
    }
    hints = no_hints ();
    hints["image-path"] = path;
    notify ("File image", "x", {}, hints);
    masked = find_all<Notifications.MaskedImage> (window_with ("File image"));
    assert_cmpint (masked.length, CompareOperator.EQ, 1);
    assert_cmpint (masked[0].pixbuf.width, CompareOperator.EQ, 3);
    // A photograph is decoded no larger than it is shown, whether named by path or by URI
    try {
        var photo = new Gdk.Pixbuf (RGB, false, 8, 600, 300);
        photo.fill (0);
        photo.save (path, "png");
        hints = no_hints ();
        hints["image-path"] = File.new_for_path (path).get_uri ();
    } catch (Error e) {
        error (e.message);
    }
    notify ("Photo", "x", {}, hints);
    masked = find_all<Notifications.MaskedImage> (window_with ("Photo"));
    assert_cmpint (masked.length, CompareOperator.EQ, 1);
    assert_cmpint (masked[0].pixbuf.width, CompareOperator.EQ, 120);
    assert_cmpint (masked[0].pixbuf.height, CompareOperator.EQ, 60);
    FileUtils.remove (path);
    DirUtils.remove (Path.get_dirname (path));

    var large = new VariantBuilder (new VariantType ("ay"));
    for (int i = 0; i < 200 * 100 * 4; i++) {
        large.add ("y", (uchar) 128);
    }
    hints = no_hints ();
    hints["image-data"] = new Variant ("(iiibii@ay)", 200, 100, 800, true, 8, 4, large.end ());
    notify ("Large raw image", "x", {}, hints);
    masked = find_all<Notifications.MaskedImage> (window_with ("Large raw image"));
    assert_cmpint (masked[0].pixbuf.width, CompareOperator.EQ, 120);
}

int main (string[] args) {
    Test.init (ref args);
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);

    /* Up before GTK: starting it forks, and it hides the display */
    var display = Environment.get_variable ("DISPLAY");
    var wayland = Environment.get_variable ("WAYLAND_DISPLAY");
    var runtime_dir = Environment.get_variable ("XDG_RUNTIME_DIR");
    test_bus = new TestDBus (TestDBusFlags.NONE);
    test_bus.add_service_dir ("/usr/share/dbus-1/services"); // as any session bus has, for the portal Granite asks
    test_bus.up ();
    if (display != null) {
        Environment.set_variable ("DISPLAY", display, true);
    }
    if (wayland != null) {
        Environment.set_variable ("WAYLAND_DISPLAY", wayland, true);
    }
    if (runtime_dir != null) {
        Environment.set_variable ("XDG_RUNTIME_DIR", runtime_dir, true);
    }
    Environment.set_variable ("DBUS_SYSTEM_BUS_ADDRESS", test_bus.get_bus_address (), true);
    // Stopping the bus at the end closes GLib's shared connections to it, which must not end the program. Held, as a
    // connection made anew would be willing to again
    DBusConnection shared_session;
    DBusConnection shared_system;
    try {
        shared_session = Bus.get_sync (BusType.SESSION);
        shared_session.exit_on_close = false;
        shared_system = Bus.get_sync (BusType.SYSTEM);
        shared_system.exit_on_close = false;
    } catch (IOError e) {
        error ("%s", e.message);
    }

    if (!Gtk.init_check ()) {
        test_bus.stop ();
        return 77;
    }
    Granite.init ();
    /* The server reads the application's settings, which are set up with its class */
    typeof (Notifications.Application).class_ref ();

    var suite = new TestSuite ("server");
    suite.add (new TestCase ("information", server_up, (fixture) => test_server_information (), server_down));
    suite.add (new TestCase ("text", server_up, (fixture) => test_bubble_text (), server_down));
    suite.add (new TestCase ("replace-and-close", server_up, (fixture) => test_replace_and_close (), server_down));
    suite.add (new TestCase ("actions", server_up, (fixture) => test_actions (), server_down));
    suite.add (new TestCase ("close-keeps-other-actions", server_up,
        (fixture) => test_close_keeps_other_actions (), server_down));
    suite.add (new TestCase ("dismiss", server_up, (fixture) => test_dismiss_button (), server_down));
    suite.add (new TestCase ("expiry", server_up, (fixture) => test_expiry (), server_down));
    suite.add (new TestCase ("quiet", server_up, (fixture) => test_quiet (), server_down));
    suite.add (new TestCase ("blocked", server_up, (fixture) => test_blocked_power_warning (), server_down));
    suite.add (new TestCase ("confirmation", server_up, (fixture) => test_volume_confirmation (), server_down));
    suite.add (new TestCase ("images", server_up, (fixture) => test_images (), server_down));
    TestSuite.get_root ().add_suite ((owned) suite);
    var result = Test.run ();
    /* Not down (): GTK keeps a connection to the bus for as long as the program runs */
    test_bus.stop ();
    return result;
}
