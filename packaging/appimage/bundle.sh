#!/bin/bash
# Makes an AppImage of a staged Athena, with this system's Qt and KDE
# Frameworks. build-in-podman.sh runs it in its container:
#   packaging/appimage/bundle.sh <stage> <output folder>
set -euo pipefail
export LC_ALL=C.UTF-8
cd "$(dirname "$0")/../.."
STAGE="$1"
OUTPUT="$2/Athena-$(sh packaging/version.sh)-x86_64.AppImage"
WORK="$(mktemp -d)"
APPDIR="$WORK/AppDir"
QT_QML="$(qtpaths6 --query QT_INSTALL_QML)"
QT_PLUGINS="$(qtpaths6 --query QT_INSTALL_PLUGINS)"
SCANNER="$(qtpaths6 --query QT_INSTALL_LIBEXECS)/qmlimportscanner"

python3 packaging/appimage/fetch-tools.py "$WORK/tools"
cp -a "$STAGE" "$APPDIR"

# QML modules: those the interface imports, those of the desktop style, which
# is chosen at run time, and everything they import in turn.
"$SCANNER" -rootPath app/qml -rootPath "$QT_QML/org/kde/desktop" -importPath "$QT_QML" > "$WORK/imports.json"
python3 - "$QT_QML" "$APPDIR/usr/qml" "$WORK/imports.json" <<'PYTHON'
import json, pathlib, shutil, sys
source, target = map(pathlib.Path, sys.argv[1:3])
modules = {pathlib.Path(i["path"]) for i in json.load(open(sys.argv[3])) if i.get("path", "").startswith(str(source))}
modules |= {source / "org/kde/desktop", source / "org/kde/kirigami"}
for module in sorted(modules):
    shutil.copytree(module, target / module.relative_to(source), dirs_exist_ok=True)
    print("QML module", module.relative_to(source))
PYTHON

# Plugins, by folder. A missing one is an error.
plugins() {
    local folder="$1" name
    shift
    mkdir -p "$APPDIR/usr/plugins/$folder"
    for name in "$@"; do
        # Unquoted: it can be a pattern.
        cp -a "$QT_PLUGINS/$folder"/$name "$APPDIR/usr/plugins/$folder/"
    done
}
plugins platforms libqxcb.so 'libqwayland*.so' libqoffscreen.so
plugins xcbglintegrations '*.so'
plugins wayland-shell-integration '*.so'
plugins wayland-graphics-integration-client '*.so'
plugins wayland-decoration-client '*.so'
plugins platformthemes libqxdgdesktopportal.so
plugins platforminputcontexts '*.so'
plugins imageformats libqsvg.so libqjpeg.so libqgif.so libqico.so libqwebp.so
plugins iconengines libqsvgicon.so
plugins kiconthemes6/iconengines KIconEnginePlugin.so
plugins tls '*.so'
plugins kf6/kirigami/platform '*.so'
plugins kf6/kwindowsystem '*.so'
printf '[Paths]\nPrefix = ../\nPlugins = plugins\nQmlImports = qml\n' > "$APPDIR/usr/bin/qt.conf"

# The libraries all of that needs. Each folder has to be named: linuxdeploy
# doesn't look into those below. It leaves some to the system that not every
# desktop has, so those are named too.
export APPIMAGE_EXTRACT_AND_RUN=1
# Debian's files are stripped already, and linuxdeploy's strip is an old one.
export NO_STRIP=1
libraries=()
for name in libOpenGL.so.0 libSM.so.6 libICE.so.6; do
    libraries+=(--library "$(ldconfig -p | awk -v name="$name" '$1 == name && /x86-64/ { print $NF; exit }')")
done
mapfile -t folders < <(find "$APPDIR/usr/plugins" "$APPDIR/usr/qml" -name '*.so' -printf '%h\n' | sort -u)
"$WORK/tools/linuxdeploy-x86_64.AppImage" --appdir "$APPDIR" \
    --desktop-file "$APPDIR/usr/share/applications/io.github.niruxx.Athena.desktop" \
    --icon-file data/icons/io.github.niruxx.Athena.svg \
    --custom-apprun packaging/appimage/AppRun \
    "${libraries[@]}" \
    "${folders[@]/#/--deploy-deps-only=}" > "$WORK/linuxdeploy.log" 2>&1 || {
    tail -n 40 "$WORK/linuxdeploy.log" >&2
    exit 1
}
# Plugins and QML modules look for them in usr/lib.
find "$APPDIR/usr/plugins" "$APPDIR/usr/qml" -name '*.so' -type f | while read -r file; do
    patchelf --set-rpath "\$ORIGIN/$(realpath --relative-to="$(dirname "$file")" "$APPDIR/usr/lib")" "$file"
done

ARCH=x86_64 "$WORK/tools/appimagetool-x86_64.AppImage" --no-appstream --runtime-file "$WORK/tools/runtime-x86_64" "$APPDIR" "$OUTPUT"
(cd "$2" && sha256sum "$(basename "$OUTPUT")" > "$(basename "$OUTPUT").sha256")
