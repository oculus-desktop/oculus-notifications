old_panel_schemas = custom_target(
    'test-old-panel-schema',
    input: 'io.elementary.desktop.wingpanel.gschema.xml',
    output: 'gschemas.compiled',
    command: [find_program('glib-compile-schemas'), '--targetdir=@OUTDIR@', meson.current_source_dir()],
    build_by_default: false,
)
