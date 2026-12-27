#!/bin/bash
# Runs tst_system against the real pacman or DNF, polkit, Flatpak and AUR in
# throwaway containers. Nothing outside them changes. Needs podman and a
# network connection; takes several minutes.
#
#   app/tests/system-test.sh arch|fedora [build|run]
#
# ATHENA_TEST_ONLY="downloads flatpaks" runs only those steps.
set -euo pipefail

DISTRO="${1:?usage: system-test.sh arch|fedora [build|run]}"
STEP="${2:-all}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="${ATHENA_SYSTEM_TEST_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/athena-system-test}/$DISTRO"
case "$DISTRO" in
    arch) IMAGE=docker.io/library/archlinux:latest ;;
    fedora) IMAGE=docker.io/library/fedora:latest ;;
    *) echo "Unknown distribution: $DISTRO" >&2; exit 2 ;;
esac
mkdir -p "$WORK"

if [ "$STEP" != run ]; then
    podman run --rm -v "$REPO_ROOT":/repo:ro,z -v "$WORK":/output:z "$IMAGE" bash /repo/app/tests/system/build.sh
fi
if [ "$STEP" != build ]; then
    podman run --rm -e ATHENA_TEST_ONLY -v "$REPO_ROOT/app/tests/system":/system:ro,z -v "$WORK":/output:ro,z "$IMAGE" bash /system/run.sh
fi
