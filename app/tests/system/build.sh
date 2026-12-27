#!/bin/bash
# In a container: builds tst_system for this distribution into /output.
set -euo pipefail
if command -v pacman > /dev/null; then
    pacman -Syu --noconfirm --needed base-devel rust cmake gettext python \
        qt6-base qt6-declarative qt6-svg kirigami qqc2-desktop-style breeze-icons kcolorscheme kconfig kcoreaddons \
        kdbusaddons ki18n kiconthemes kio knotifications kservice kstatusnotifieritem kwindowsystem > /dev/null
else
    dnf install -y -q cargo rust cmake gcc-c++ gettext python3 dbus-daemon \
        qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg kf6-kirigami-devel kf6-qqc2-desktop-style breeze-icon-theme kf6-breeze-icons-devel \
        kf6-kcolorscheme-devel kf6-kconfig-devel kf6-kcoreaddons-devel kf6-kdbusaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel \
        kf6-kio-devel kf6-knotifications-devel kf6-kservice-devel kf6-kstatusnotifieritem-devel kf6-kwindowsystem-devel > /dev/null
fi
# Only the build folder is kept, so building again is quick.
mkdir -p /source /output/build
tar -C /repo --exclude=./target --exclude=./app/build --exclude="./dist-*" --exclude=./.git -cf - . | tar -C /source -xf -
cmake -S /source/app -B /output/build -DCMAKE_BUILD_TYPE=Release > /dev/null
cmake --build /output/build --target tst_system -j "$(nproc)"
install -m755 "$(find /output/build -name tst_system -type f)" /output/tst_system
