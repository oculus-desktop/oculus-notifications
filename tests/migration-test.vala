// Choices saved at the old path move to where the server reads them. Run with settings kept in memory.
const string SCHEMA = "io.elementary.notifications.applications";

int main () {
    var parent = new Settings ("io.elementary.notifications").path;
    var old = new Settings.with_path (SCHEMA, "/com/oculusdesktop/notifications/applications/org.example.App/");
    var current = new Settings.with_path (SCHEMA, parent + "applications/org.example.App/");
    var untouched = new Settings.with_path (SCHEMA, parent + "applications/org.example.Other/");
    old.set_boolean ("bubbles", false);
    old.set_boolean ("remember", false);
    current.set_boolean ("bubbles", true);
    current.set_boolean ("sounds", false);

    Notifications.Migration.run (parent, { "org.example.App", "org.example.Other" });
    Notifications.Migration.run (parent, { "org.example.App", "org.example.Other" });

    assert (!current.get_boolean ("bubbles"));
    assert (!current.get_boolean ("remember"));
    assert (!current.get_boolean ("sounds"));
    assert (old.get_user_value ("bubbles") == null && old.get_user_value ("remember") == null);
    assert (untouched.get_user_value ("bubbles") == null);
    print ("ok\n");
    return 0;
}
