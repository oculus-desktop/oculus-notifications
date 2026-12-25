# Built only for `meson test`
src = meson.project_source_root() / 'src'

test_schemas = custom_target(
    'test-panel-schema',
    input: 'schemas' / 'io.elementary.desktop.wingpanel.gschema.xml',
    output: 'gschemas.compiled',
    command: [find_program('glib-compile-schemas'), '--targetdir=@OUTDIR@', meson.current_source_dir() / 'schemas'],
    build_by_default: false,
)

subdir('schemas-old-panel')

server_test = executable(
    'server-test',
    'ServerTest.vala',
    src / 'AbstractBubble.vala',
    src / 'Application.vala',
    src / 'Bubble.vala',
    src / 'CanberraGtk4.vala',
    src / 'Confirmation.vala',
    src / 'DBus.vala',
    src / 'FdoActionGroup.vala',
    src / 'Migration.vala',
    src / 'Notification.vala',
    src / 'Widgets' / 'MaskedImage.vala',
    src / 'Widgets' / 'Symbol.vala',
    css_gresource,
    dependencies: [
        dependency('libcanberra'),
        dependency('glib-2.0'),
        dependency('gobject-2.0'),
        dependency('gio-2.0'),
        dependency('granite-7'),
        dependency('gtk4'),
        dependency('gtk4-wayland'),
        dependency('libadwaita-1'),
        dependency('wayland-client'),
        oculus_desktop_shell_dep
    ],
    build_by_default: false,
)

# The test is the notification server on the bus, so it only runs on a bus of its own
dbus_run_session = find_program('dbus-run-session', required: false)
if dbus_run_session.found()
    test('server', dbus_run_session,
        args: ['--', server_test],
        env: [
            'GSETTINGS_BACKEND=memory',
            'GSETTINGS_SCHEMA_DIR=' + meson.project_build_root() + ':' + meson.current_build_dir(),
        ],
        depends: [server_test, test_schemas, app_schemas],
        timeout: 60,
    )
    # A panel schema that lacks the key the bubbles look for hides any panel that is installed
    test('server-without-panel', dbus_run_session,
        args: ['--', server_test, '-p', '/server/text'],
        env: [
            'GSETTINGS_BACKEND=memory',
            'GSETTINGS_SCHEMA_DIR=' + meson.project_build_root() + ':' + meson.current_build_dir() / 'schemas-old-panel',
        ],
        depends: [server_test, old_panel_schemas, app_schemas],
        timeout: 60,
    )
endif
