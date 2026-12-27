#!/bin/bash
# Builds the Debian package inside a debian:stable container (Qt 6 and
# KDE Frameworks from Debian itself). Debian 13 is the oldest supported release;
# Ubuntu 24.04 has no KDE Frameworks 6. Writes
# dist-debian/. Run on a host with podman.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="$REPO_ROOT/dist-debian"
mkdir -p "$OUT_DIR"
VERSION="$(sh "$REPO_ROOT/packaging/version.sh" tilde)"

podman run --rm \
    -v "$REPO_ROOT":/repo:ro,Z \
    -v "$OUT_DIR":/output:Z \
    -e VERSION="$VERSION" \
    docker.io/library/debian:stable \
    bash -c '
        set -euo pipefail
        # Only loaded at run time, so nothing links to them.
        QML="qml6-module-qtquick-controls qml6-module-qtquick-dialogs qml6-module-qtquick-layouts qml6-module-qtquick-shapes qml6-module-qtquick-templates
            qml6-module-qtquick-window qml6-module-qtqml-workerscript qml6-module-qtcore qml6-module-org-kde-config qml6-module-org-kde-kirigami qml6-module-org-kde-desktop"
        PLUGINS="qt6-svg-plugins"
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends curl build-essential cmake gettext python3 dbus-daemon ca-certificates \
            qt6-base-dev qt6-declarative-dev qt6-svg-dev libkirigami-dev libkf6breezeicons-dev libkf6colorscheme-dev libkf6config-dev \
            libkf6coreaddons-dev libkf6dbusaddons-dev libkf6i18n-dev libkf6iconthemes-dev libkf6kio-dev libkf6notifications-dev \
            libkf6service-dev libkf6statusnotifieritem-dev libkf6windowsystem-dev \
            $QML $PLUGINS
        curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain 1.92.0
        . "$HOME/.cargo/env"
        mkdir /build
        tar -C /repo --exclude=./target --exclude=./app/build --exclude="./dist-*" -cf - . | tar -C /build -xf -
        cd /build
        DESTDIR=/stage sh packaging/build.sh
        install -Dm644 LICENSE /stage/usr/share/doc/athena/copyright
        ARCH="$(dpkg --print-architecture)"
        # What the binary links to, with the versions it needs.
        mkdir -p /stage/DEBIAN debian
        printf "Source: athena\n\nPackage: athena\nArchitecture: any\n" > debian/control
        LIBRARIES="$(dpkg-shlibdeps -O /stage/usr/bin/athena | sed -n "s/^shlibs:Depends=//p")"
        cat > /stage/DEBIAN/control <<CONTROL
Package: athena
Version: $VERSION
Section: admin
Priority: optional
Architecture: $ARCH
Maintainer: niruxxdaboi <perezkyle98@protonmail.com>
Depends: curl, $LIBRARIES, $(echo $QML $PLUGINS | sed "s/ /, /g"), breeze-icon-theme, pkexec | policykit-1, policykit-1-gnome | polkit-1-auth-agent
Suggests: flatpak, snapd, appstream, libjxl-tools, snapper, timeshift
Homepage: https://github.com/niruxx/Athena
Description: package manager for APT, Flatpak, and Snap
 Install, update, and remove software from every source on the system
 in one Qt app: searches all of them at once, lists everything installed,
 and runs each change in a window with its progress and full output.
CONTROL
        dpkg-deb --build --root-owner-group /stage "/output/athena_${VERSION}_${ARCH}.deb"
        chmod 666 /output/*.deb
    '

echo "Debian package written to $OUT_DIR"
