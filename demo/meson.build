executable(
    'com.oculusdesktop.notifications.demo',
    'Application.vala',
    'MainWindow.vala',
    dependencies : [
        dependency ('granite-9', version: '>=9.0.0'),
        dependency ('gtk4'),
    ],
    install : true
)

applications_dir = join_paths(
    get_option('prefix'),
    get_option('datadir'),
    'applications'
)

install_data(
    'com.oculusdesktop.notifications.demo.desktop',
    install_dir: applications_dir
)
