# Notifications
A Gtk notification server for Oculus Desktop.

Based on upstream work by elementary, Inc. ([elementary/notifications](https://github.com/elementary/notifications)).

## Building, Testing, and Installation

You'll need the following dependencies:
* libcanberra
* libgranite-7-dev (>=7.7.0)
* libgtk-4-dev (>=4.20)
* libadwaita-1-dev (>=1.0.0)
* meson
* valac

Run `meson build` to configure the build environment. Change to the build directory and run `ninja` to build

    meson build --prefix=/usr
    cd build
    ninja

To install, use `ninja install`, then execute with `com.oculusdesktop.notifications`

    ninja install
    com.oculusdesktop.notifications
