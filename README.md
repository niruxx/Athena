<div align="center">

<img src="data/icons/io.github.niruxx.Athena.svg" width="96" alt="">

# Athena

**One place for every package on your Linux system.**

Install, update, and remove software from your distribution's package manager (pacman, DNF, or APT), Flatpak, and Snap, in one app for KDE Plasma and other Linux desktops.

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Build and test](https://github.com/niruxx/Athena/actions/workflows/build.yml/badge.svg)](https://github.com/niruxx/Athena/actions/workflows/build.yml)

<img src="docs/screenshots/home.png" width="88%" alt="Software Home, with a featured application and categories">

</div>

> [!NOTE]
> Athena's interface is moving from GTK 4 to **Qt 6 and Kirigami**. The packages for Arch and Fedora build the Qt version. It has not been released yet. Real installs, updates and removals pass on both in containers, but it needs more use on real desktops: see [FEATURE_PARITY.md](FEATURE_PARITY.md). The AppImage is still the GTK version.

## What it does today

- **Desktop integration:** optional periodic update checks with desktop notifications, a Background portal consent request, and an Update/Quit tray menu on compatible desktops. Checks run without installing packages; review opens Athena.
- **Localization:** gettext catalogs, a Spanish starter translation, and AppStream metadata for software centers.
- **Home and Tools:** source update counts, installed totals, cache sizes, recent activity, cleanup previews, configuration/Flatpak backups, portable package lists, and Snapper/Timeshift integration with optional snapshots before transactions. See [Tools and recovery](docs/tools-and-recovery.md).
- **Discover:** an application grid or list backed by native and Flatpak AppStream catalogs, with categories, merged source choices, package/dependency queries, and repository/architecture filters.
- **AUR on Arch:** RPC search, foreign-package updates, dependency planning, and mandatory build-file review before execution. Full updates open AUR review after other sources finish.
- **Arch tools:** unread news on Home, a news check before full updates, PKGBUILD viewing, helper management, and ranked mirror previews with backups. DNF has a fastestmirror setting.
- **Flatpak and Snap tools:** Flatpak permissions, app-data sizes/open/clear, and leftovers; Snap channels, revision revert, enable/disable, interface connections, and confinement information.
- **Search every source at once:** results arrive source by source, best name matches first, with a source filter.
- **Installed:** everything installed, with app names and icons from desktop files, an Apps only filter, and batch actions. Search, Installed, and Updates support selection and row context menus.
- **Updates:** pending updates grouped by source. Update one package, a whole source (its full update: `pacman -Syu`, `dnf upgrade`, `apt-get upgrade`, `flatpak update`, `snap refresh`), or everything at once.
- **Details:** package descriptions, versions, source choices, cached screenshots from available AppStream metadata, and desktop launching. Flatpak apps include a sandbox summary and permissions editor; pacman packages include cache and Arch Linux Archive version choices.
- **Groups and History:** search package groups, inspect installed members, install missing members, or remove installed ones. Browse raw source logs or a combined activity timeline.
- **Preferences and setup:** choose appearance, startup page, confirmation and terminal behavior, package row options, metadata expiry, and transaction logging. Manage Flatpak/Snap support and check for new Athena releases.
- **Downloads:** choose a folder and download selected packages with or without dependencies. Flatpak uses its own cache.
- **Repositories:** switch each repository or Flatpak remote on or off, add new ones (including COPR on Fedora), and update package lists.
- **See before you commit:** installs and removals show the resolved plan, with the dependencies pulled in or cleaned up, before anything runs.
- **Watch it happen:** every change runs in a window with a progress bar read from the package manager's own output, the current step, and the full log. Failures say why in plain words, including a dismissed password prompt or a missing polkit agent.
- **Fits your desktop:** the app follows your system's colors, accent, fonts and icons, or uses its own dark theme. The sidebar collapses to icons in narrow windows.

<table>
<tr>
<td width="50%"><img src="docs/screenshots/confirm.png" alt="Install confirmation with the dependency plan"></td>
<td width="50%"><img src="docs/screenshots/terminal.png" alt="An update running, with its progress"></td>
</tr>
<tr>
<td><img src="docs/screenshots/installed.png" alt="Installed packages"></td>
<td><img src="docs/screenshots/repositories.png" alt="Repositories with on/off switches"></td>
</tr>
<tr>
<td><img src="docs/screenshots/updates.png" alt="Updates with an inspector"></td>
<td><img src="docs/screenshots/aur-review.png" alt="Mandatory AUR build-file review"></td>
</tr>
<tr>
<td><img src="docs/screenshots/tools.png" alt="Storage and recovery tools"></td>
<td><img src="docs/screenshots/narrow.png" alt="Athena in a narrow window"></td>
</tr>
</table>

## Supported systems

| Distribution family | Package manager | |
| --- | --- | --- |
| Arch Linux and derivatives | pacman | tested |
| Fedora / RHEL | dnf5 or dnf | implemented, parsers unit-tested |
| Debian / Ubuntu | APT | implemented, parsers unit-tested; no packages for now |
| Any of the above | Flatpak | tested |
| Any of the above | Snap | implemented, parsers unit-tested |

AUR builds on Arch use mandatory editable PKGBUILD review, including dependency build files and diffs against previous approvals. Athena builds exactly the approved local copy with makepkg; optional paru/yay helper management is also available. See [implementation notes](docs/catalog-and-aur.md).

## Building

You need Rust 1.92 or newer, CMake, Qt 6.8+ and KDE Frameworks 6.13+. Ubuntu 24.04 is too old: it has no KDE Frameworks 6.

```bash
# Arch
sudo pacman -S --needed base-devel rust cmake gettext python git curl qt6-base qt6-declarative qt6-svg kirigami \
  qqc2-desktop-style breeze-icons kcolorscheme kconfig kcoreaddons kdbusaddons ki18n kiconthemes kio \
  knotifications kservice kstatusnotifieritem kwindowsystem
# Optional: native catalog, JPEG XL icons, mirror ranking
sudo pacman -S archlinux-appstream-data libjxl reflector
```

For Fedora, the package list is in [packaging/fedora/build-in-podman.sh](packaging/fedora/build-in-podman.sh).

```bash
git clone https://github.com/niruxx/Athena.git
cd Athena
sh packaging/build.sh       # builds and tests in app/build
app/build/athena
sudo cmake --install app/build --strip   # optional: installs to /usr
```

The tests never touch your packages: they run against [fake package managers](docs/qt-migration.md#tests), or in [throwaway containers](docs/qt-migration.md#real-packages). The GTK version still builds with `cargo run --release -p athena`.

`cargo run -p athena-core --example probe` prints what each backend sees on your system (installed counts, updates, a test search, repositories) without changing anything.

### Packages

Each distribution's package is built in a container of that distribution, so it links against its own Qt:

```bash
packaging/arch/build-in-podman.sh     # dist-arch/athena-….pkg.tar.zst
packaging/fedora/build-in-podman.sh   # dist-fedora/athena-….rpm
```

These need [podman](https://podman.io/). CI builds both on every push. Debian and Ubuntu packages are on hold.

## Privileges

Athena never asks for or stores your password. Changes to the system run through [`pkexec`](https://www.freedesktop.org/software/polkit/docs/latest/pkexec.1.html), so your desktop's own authentication dialog asks. Flatpak uses its own polkit integration the same way.

That dialog comes from a polkit authentication agent running in your session. Full desktops start one, but bare compositors (niri, Hyprland, sway) often don't. When none is running, Athena starts an installed one (polkit-gnome, polkit-kde, lxqt-policykit, and others). The packages depend on one so there's always an agent to start.

Searching, listing, and previews never need a password.

## Project layout

```
crates/athena-core    backends (pacman, DNF, APT, Flatpak, Snap, AUR), process running, polkit, parsers. No GUI
crates/athena-bridge  the service layer between the core and the interface
app/                  the Qt 6 / Kirigami application, its tests and translations
crates/athena         the GTK 4 version, kept until the Qt version has been validated
data/                 desktop entry, metadata and icons
packaging/            build script, PKGBUILD, Fedora container build (Debian's is on hold)
```

## Changelog and license

See [CHANGELOG.md](CHANGELOG.md). Athena is licensed under the [GNU General Public License v3.0](LICENSE).

## Desktop and release notes

Enable background package checks in Preferences to request desktop permission.
The default interval is four hours; closing a window then keeps checks running.
Use Quit to end the process. Login startup is managed by the Background portal.
Desktops with a system tray also get a tray menu; the others only get notifications.

See [release and packaging notes](docs/releasing.md), [translation instructions](app/po/README.md),
and the [Flathub readiness assessment](packaging/flatpak/README.md).
