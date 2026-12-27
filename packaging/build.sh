#!/bin/sh
# Builds, tests and stages Athena. Every distribution's package uses this, so
# they all lay files out the same way. Run from anywhere:
#   DESTDIR=/tmp/stage sh packaging/build.sh [build folder]
# PREFIX defaults to /usr. ATHENA_SKIP_TESTS=1 leaves the tests out.
# packaging/install.sh stages the GTK version instead.
set -eu
cd "$(dirname "$0")/.."
BUILD="${1:-app/build}"
JOBS="${JOBS:-$(nproc)}"
cmake -S app -B "$BUILD" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="${PREFIX:-/usr}"
cmake --build "$BUILD" -j "$JOBS"
if [ "${ATHENA_SKIP_TESTS:-0}" != 1 ]; then
    CARGO_TARGET_DIR="$BUILD/cargo" cargo test --release --locked -p athena-core -p athena-bridge
    ctest --test-dir "$BUILD" -j "$JOBS" --output-on-failure
fi
if [ -n "${DESTDIR:-}" ]; then cmake --install "$BUILD" --strip; fi
