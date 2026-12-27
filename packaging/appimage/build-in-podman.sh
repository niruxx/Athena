#!/bin/bash
# Builds the AppImage inside a debian:13 container: the oldest distribution
# with the Qt and KDE Frameworks Athena needs, so the result runs on it and
# everything newer. Writes dist-appimage/. Run on a host with podman.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="$REPO_ROOT/dist-appimage"
mkdir -p "$OUT_DIR"

podman run --rm \
    -v "$REPO_ROOT":/repo:ro,Z \
    -v "$OUT_DIR":/output:Z \
    docker.io/library/debian:13 \
    bash -c '
        set -euo pipefail
        # Only loaded at run time, so nothing links to them.
        QML="qml6-module-qtquick-controls qml6-module-qtquick-dialogs qml6-module-qtquick-layouts qml6-module-qtquick-shapes qml6-module-qtquick-templates
            qml6-module-qtquick-window qml6-module-qtqml-workerscript qml6-module-qtcore qml6-module-org-kde-config qml6-module-org-kde-kirigami qml6-module-org-kde-desktop"
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends curl build-essential cmake gettext python3 dbus-daemon ca-certificates desktop-file-utils \
            qt6-base-dev qt6-declarative-dev qt6-svg-dev libkirigami-dev libkf6breezeicons-dev libkf6colorscheme-dev libkf6config-dev \
            libkf6coreaddons-dev libkf6dbusaddons-dev libkf6i18n-dev libkf6iconthemes-dev libkf6kio-dev libkf6notifications-dev \
            libkf6service-dev libkf6statusnotifieritem-dev libkf6windowsystem-dev \
            $QML qt6-svg-plugins qt6-image-formats-plugins qt6-xdgdesktopportal-platformtheme libkf6iconthemes-bin qt6-wayland qt6-declarative-dev-tools libkirigami-data file patchelf
        curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain 1.92.0
        . "$HOME/.cargo/env"
        mkdir /build
        tar -C /repo --exclude=./target --exclude=./app/build --exclude="./dist-*" -cf - . | tar -C /build -xf -
        cd /build
        DESTDIR=/stage sh packaging/build.sh
        bash packaging/appimage/bundle.sh /stage /output
        chmod a+rwX /output/*
    '

# On a system without Qt, so that anything left out shows. These libraries come
# with every desktop.
podman run --rm \
    -v "$REPO_ROOT/packaging/appimage":/appimage:ro,Z \
    -v "$OUT_DIR":/output:ro,Z \
    docker.io/library/debian:13 \
    bash -c '
        set -euo pipefail
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq
        apt-get install -y -qq --no-install-recommends curl dbus-daemon libegl1 libfontconfig1 libgl1 libharfbuzz0b libx11-xcb1 > /dev/null
        bash /appimage/check.sh /output/Athena-*-x86_64.AppImage
    '

echo "AppImage written to $OUT_DIR"
