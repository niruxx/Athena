#!/bin/bash
# Starts an AppImage without a display, and fails if it doesn't stay up or
# complains about something missing:
#   packaging/appimage/check.sh Athena-….AppImage
set -euo pipefail
FILE="$(realpath "$1")"
HOME="$(mktemp -d)"
export HOME LC_ALL=C.UTF-8 APPIMAGE_EXTRACT_AND_RUN=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME
"$FILE" --version

# Every library of every plugin, as not all are used without a display.
(cd "$HOME" && "$FILE" --appimage-extract > /dev/null)
missing="$(find "$HOME/squashfs-root/usr" -type f \( -name '*.so*' -o -name athena \) -exec ldd {} + 2> /dev/null | grep "not found" | sort -u || true)"
if [[ -n "$missing" ]]; then
    echo "Libraries missing from the AppImage:" >&2
    echo "$missing" >&2
    exit 1
fi

status=0
timeout 15 dbus-run-session -- "$FILE" > "$HOME/log" 2>&1 || status=$?
cat "$HOME/log"
if [[ $status != 124 ]]; then
    echo "Athena stopped by itself (exit code $status)" >&2
    exit 1
fi
if grep -E "is not installed|cannot open shared object|Cannot load library|No such file|failed to load|is not a type|Could not find the Qt platform" "$HOME/log"; then
    echo "Something is missing from the AppImage" >&2
    exit 1
fi
echo "The AppImage starts"
