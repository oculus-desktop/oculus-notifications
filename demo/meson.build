executable(
    'com.oculusdesktop.notifications.demo',
    'Application.vala',
    'MainWindow.vala',
    dependencies : [
        dependency ('granite-7', version: '>=7.7.0'),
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
