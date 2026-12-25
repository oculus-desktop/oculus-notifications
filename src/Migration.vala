/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop
 */

// Settings and the notification panel once saved the per-app choices under /com/oculusdesktop/notifications/, where this
// server never looked. What a person chose there is moved to where the server reads.
namespace Notifications.Migration {
    private const string SCHEMA = "io.elementary.notifications.applications";
    private const string OLD_PATH = "/com/oculusdesktop/notifications/applications/%s/";

    // parent_path is the path of io.elementary.notifications. The old values are the later choice, so they win; they are
    // cleared once moved, which makes a second run do nothing.
    public void run (string parent_path, string[] app_ids) {
        var source = SettingsSchemaSource.get_default ();
        var schema = source != null ? source.lookup (SCHEMA, true) : null;
        if (schema == null) {
            return;
        }

        foreach (unowned var id in app_ids) {
            var old = new Settings.full (schema, null, OLD_PATH.printf (id));
            Settings? current = null;
            foreach (unowned var key in schema.list_keys ()) {
                var value = old.get_user_value (key);
                if (value == null) {
                    continue;
                }
                if (current == null) {
                    current = new Settings.full (schema, null, "%sapplications/%s/".printf (parent_path, id));
                }
                current.set_value (key, value);
                old.reset (key);
            }
        }
    }

    // Every id the per-app choices can be saved under
    public string[] app_ids () {
        string[] ids = { "gala-other" };
        foreach (unowned var app in AppInfo.get_all ()) {
            var id = app.get_id ();
            if (id != null) {
                ids += id.replace (".desktop", "");
            }
        }
        return ids;
    }
}
