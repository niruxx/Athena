# Desktop integration and releasing

Version 5.0.0-rc2, a release candidate, is prepared in Cargo, native packaging and AppStream metadata.
No tag, GitHub release or Flathub submission is created by the local implementation.
The roadmap keeps publication and unverified distribution formats open.

- `sh packaging/build.sh` builds and runs every test. Each package build in
  `packaging/` does the same in a container of its distribution.
- `ctest` includes the portal and tray test, on a private bus.
- Before releasing, work through the items marked 🟡 in
  [FEATURE_PARITY.md](../FEATURE_PARITY.md).

## Background checks

Preferences has an opt-in switch and a 15–1440 minute interval, defaulting to four
hours. Athena requests `org.freedesktop.portal.Background.RequestBackground`
before starting checks or its tray. The portal manages login startup using the
installed executable (or persistent AppImage path) with `--background`. Moving an
AppImage requires re-enabling the preference to update its login command.

Denied or unavailable portal access disables the preference and reports the error.
Disabling during a pending request closes it. Disabling after approval requests
removal of portal-managed login startup. A portal may grant background permission
without granting autostart; login behavior follows the desktop's response.

Checks run on workers using the enabled sources' read-only update queries. They
use each backend's metadata behavior, so a source with stale local metadata may
need a normal foreground refresh. They never install packages or prompt for
administrator access. Identical package/version results do not repeatedly notify.
Notifications and tray actions open Athena's existing review/confirmation flow.

A temporary application hold keeps a pending consent request alive. Approval keeps
the app running after the window closes; Quit ends it. The tray exports
StatusNotifierItem and DBusMenu only while background checks are enabled and
registers with a watcher when it appears. GNOME does not require a tray.

## Checks

```
sh packaging/build.sh
cargo clippy --locked --workspace -- -D warnings
appstreamcli validate --no-net data/io.github.niruxx.Athena.metainfo.xml
desktop-file-validate data/io.github.niruxx.Athena.desktop
```

## Distribution artifacts

`packaging/{arch,fedora,appimage}/build-in-podman.sh` each build in a container
and lay out the same files through `packaging/build.sh`. No host packages are
installed.

The AppImage is built on **Debian 13**, the oldest distribution with the Qt and
KDE Frameworks Athena needs. It runs there and on anything newer.
`packaging/appimage/bundle.sh` adds the QML modules and Qt plugins, then
`check.sh` starts the result without a display and fails if anything is missing.
After importing a new QML module or using a new kind of plugin, run it again.

The build tools are pinned in `tools.json`. Use numbered releases: upstream
replaces the files of "continuous" ones, and the checksum then fails.

`AppRun` puts the bundle first in `XDG_DATA_DIRS`. `athena-core` gives package
tools the system's value back.

The [Flathub assessment](../packaging/flatpak/README.md) records the remaining
host-companion work and external permission review. There is no working Flatpak
artifact or Flathub approval yet.

## Publication

After CI artifacts pass and the remaining integration limits are accepted, review
`CHANGELOG.md`, the metainfo release date and version consistency, then commit and
tag `v4.0.0`. Create the GitHub release with verified artifacts and checksums.
This is a separate publication step; these instructions do not publish anything.
