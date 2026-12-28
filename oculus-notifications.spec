
Name:           oculus-notifications
Version:        27.0
Release:        %autorelease -b 15
Summary:        Notification server of Oculus Desktop
License:        GPL-3.0-or-later AND LGPL-2.1-or-later
URL:            https://github.com/oculus-desktop/oculus-notifications
# This spec lives in the source repository; the archive is "git archive" of the released commit
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  xorg-x11-server-Xvfb
BuildRequires:  dbus-daemon
BuildRequires:  gcc
BuildRequires:  vala
BuildRequires:  gettext
BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib
BuildRequires:  sassc
BuildRequires:  git
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(granite-7)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(gtk4-wayland)
BuildRequires:  pkgconfig(libadwaita-1)
BuildRequires:  pkgconfig(libcanberra)
BuildRequires:  pkgconfig(wayland-client)
BuildRequires:  pkgconfig(wayland-scanner)
BuildRequires:  libcanberra-devel
BuildRequires:  pkgconfig(libadwaita-1)
Requires:       oculus-gala >= 27.0-21

%description
Shows the notifications apps send, as bubbles on the screen.

It originated at elementary OS (https://github.com/elementary/notifications)
and is now maintained by Oculus Desktop.

%prep
%autosetup

%build
%meson 
%meson_build

%install
%meson_install

%check
xvfb-run -a dbus-run-session -- meson test -C %{_vpath_builddir} --print-errorlogs

%files
%license LICENSE
%{_bindir}/com.oculusdesktop.notifications
%{_bindir}/com.oculusdesktop.notifications.demo
%{_datadir}/applications/com.oculusdesktop.notifications.demo.desktop
%{_datadir}/glib-2.0/schemas/com.oculusdesktop.notifications.gschema.xml
%{_datadir}/icons/hicolor/32x32/apps/com.oculusdesktop.notifications.svg
%{_datadir}/icons/hicolor/32x32@2/apps/com.oculusdesktop.notifications.svg
%{_datadir}/icons/hicolor/48x48/apps/com.oculusdesktop.notifications.svg
%{_datadir}/icons/hicolor/48x48@2/apps/com.oculusdesktop.notifications.svg
%{_metainfodir}/com.oculusdesktop.notifications.metainfo.xml

%changelog
%autochangelog
