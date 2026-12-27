#!/bin/bash
# Builds the Arch Linux package inside an archlinux:latest container, so it
# links against Arch's own Qt and glibc rather than the host's. Run from
# anywhere on a host with podman; writes dist-arch/.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="$REPO_ROOT/dist-arch"
mkdir -p "$OUT_DIR"

podman run --rm \
    -v "$REPO_ROOT":/repo:ro,Z \
    -v "$OUT_DIR":/output:Z \
    docker.io/library/archlinux:latest \
    bash -c '
        set -euo pipefail
        pacman -Syu --noconfirm --needed base-devel git rust cmake gettext python polkit polkit-gnome \
            qt6-base qt6-declarative qt6-svg kirigami qqc2-desktop-style breeze-icons kcolorscheme kconfig kcoreaddons \
            kdbusaddons ki18n kiconthemes kio knotifications kservice kstatusnotifieritem kwindowsystem
        useradd -m builder
        mkdir /home/builder/repo
        # The source without build output (target/ can be gigabytes).
        tar -C /repo --exclude=./target --exclude=./app/build --exclude="./dist-*" -cf - . | tar -C /home/builder/repo -xf -
        chown -R builder:builder /home/builder/repo
        chmod 777 /output
        su builder -c "cd /home/builder/repo/packaging/arch && BUILDDIR=/home/builder/build PKGDEST=/output makepkg -f --noconfirm"
    '

echo "Arch package written to $OUT_DIR"
