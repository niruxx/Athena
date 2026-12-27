#!/bin/bash
# Builds the Fedora RPM inside a fedora:latest container (Qt 6 and
# KDE Frameworks from Fedora itself), using Fedora's own Rust. Writes
# dist-fedora/. Run on a host with podman.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="$REPO_ROOT/dist-fedora"
mkdir -p "$OUT_DIR"
VERSION="$(sh "$REPO_ROOT/packaging/version.sh" tilde)"

podman run --rm \
    -v "$REPO_ROOT":/repo:ro,Z \
    -v "$OUT_DIR":/output:Z \
    -e VERSION="$VERSION" \
    docker.io/library/fedora:latest \
    bash -c '
        set -euo pipefail
        dnf install -y cargo rust cmake gcc-c++ gettext python3 dbus-daemon rpm-build \
            qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg kf6-kirigami-devel kf6-qqc2-desktop-style breeze-icon-theme kf6-breeze-icons-devel \
            kf6-kcolorscheme-devel kf6-kconfig-devel kf6-kcoreaddons-devel kf6-kdbusaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel \
            kf6-kio-devel kf6-knotifications-devel kf6-kservice-devel kf6-kstatusnotifieritem-devel kf6-kwindowsystem-devel
        mkdir /build
        tar -C /repo --exclude=./target --exclude=./app/build --exclude="./dist-*" -cf - . | tar -C /build -xf -
        cd /build
        DESTDIR=/stage sh packaging/build.sh
        sed "s/@VERSION@/$VERSION/" packaging/fedora/athena.spec > /tmp/athena.spec
        rpmbuild -bb --define "_stage /stage" --define "_topdir /tmp/rpm" --define "_license_file /build/LICENSE" /tmp/athena.spec
        cp -v /tmp/rpm/RPMS/*/*.rpm /output/
        chmod 666 /output/*.rpm
    '

echo "Fedora package written to $OUT_DIR"
