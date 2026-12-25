project(
    'com.oculusdesktop.notifications', 'vala', 'c',
    version: '27.0',
    meson_version : '>= 0.57'
)

gnome = import('gnome')
i18n = import('i18n')

add_global_arguments('-DGETTEXT_PACKAGE="@0@"'.format (meson.project_name()), language:'c')

css_gresource = gnome.compile_resources(
    'css-resource',
    join_paths('data', 'notifications.gresource.xml'),
    source_dir: 'data'
)

subdir('protocol')

executable(
    meson.project_name(),
    'src/AbstractBubble.vala',
    'src/Application.vala',
    'src/Bubble.vala',
    'src/CanberraGtk4.vala',
    'src/Confirmation.vala',
    'src/DBus.vala',
    'src/FdoActionGroup.vala',
    'src/Main.vala',
    'src/Migration.vala',
    'src/Notification.vala',
    'src/Widgets/MaskedImage.vala',
    'src/Widgets/Symbol.vala',
    css_gresource,
    dependencies: [
        dependency ('libcanberra'),
        dependency ('glib-2.0'),
        dependency ('gobject-2.0'),
        dependency ('gio-2.0'),
        dependency ('granite-7', version: '>=7.7.0'),
        dependency ('gtk4', version: '>=4.20'),
        dependency('gtk4-wayland'),
        dependency ('libadwaita-1'),
        dependency('wayland-client'),
        oculus_desktop_shell_dep
    ],
    install : true
)

migration_test = executable(
    'migration-test',
    'tests/migration-test.vala',
    'src/Migration.vala',
    dependencies: [dependency('gio-2.0')],
    install: false
)
subdir('data')

# The schema compiled where the test can find it (data/ is only installed)
app_schemas = custom_target(
    'test-schemas',
    input: 'data/notifications.gschema.xml',
    output: 'gschemas.compiled',
    command: [find_program('glib-compile-schemas'), '--targetdir=@OUTDIR@', meson.current_source_dir() / 'data'],
    build_by_default: true,
)
test('migration', migration_test, env: ['GSETTINGS_BACKEND=memory', 'GSETTINGS_SCHEMA_DIR=' + meson.current_build_dir()])
subdir('tests')
subdir('demo')
subdir('po')

gnome.post_install(
    glib_compile_schemas: true,
    gtk_update_icon_cache: true
)
