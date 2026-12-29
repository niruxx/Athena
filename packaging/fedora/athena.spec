# Packages an already-built Athena: build-in-podman.sh compiles it with
# packaging/build.sh and stages it under %{_stage}, so this
# only collects those files.
Name:           athena
Version:        @VERSION@
Release:        1%{?dist}
Summary:        Package manager for DNF, Flatpak, and Snap
License:        GPL-3.0-or-later
URL:            https://github.com/niruxx/Athena

# rpmbuild finds the libraries; these are only loaded at run time.
Requires:       kf6-kirigami
Requires:       kf6-qqc2-desktop-style
Requires:       kf6-kconfig
Requires:       qt6-qtdeclarative
Requires:       qt6-qtsvg
Requires:       breeze-icon-theme
Requires:       polkit
Requires:       curl
# pkexec's password prompt needs an agent; any one will do.
Requires:       (polkit-gnome or polkit-kde or lxqt-policykit or mate-polkit or xfce-polkit)
Suggests:       flatpak
Suggests:       snapd
Suggests:       appstream-data
Suggests:       libjxl-tools
Suggests:       snapper
Suggests:       timeshift

%description
Install, update, and remove software from every source on the system in
one Qt app: searches all of them at once, lists everything installed, and
runs each change in a window with its progress and full output.

%install
cp -a %{_stage}/. %{buildroot}/
install -Dm644 %{_license_file} %{buildroot}%{_licensedir}/%{name}/LICENSE

%files
%license %{_licensedir}/%{name}/LICENSE
%{_bindir}/athena
%{_datadir}/applications/io.github.niruxx.Athena.desktop
%{_datadir}/knotifications6/athena.notifyrc
%{_datadir}/glib-2.0/schemas/io.github.niruxx.Athena.gschema.xml
%{_datadir}/icons/hicolor/*/apps/io.github.niruxx.Athena.*

%{_datadir}/metainfo/io.github.niruxx.Athena.metainfo.xml
%{_datadir}/locale/*/LC_MESSAGES/athena.mo
