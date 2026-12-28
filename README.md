<h1 align="center"><img src="docs/images/banner.svg" alt="Athena: one place for every package on your Linux system" width="100%"></h1>

<p align="center">
  Install, update, and remove software from your distribution's package manager (pacman, DNF, or APT), Flatpak, and Snap,
  in one app for KDE Plasma and other Linux desktops.
</p>

<p align="center">
  <a href="https://github.com/niruxx/Athena/releases/latest"><b>Download</b></a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#what-it-does-today">Features</a> ·
  <a href="#install">Install</a> ·
  <a href="#building">Building</a> ·
  <a href="CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-blue.svg" alt="License: GPL v3"></a>
  <a href="https://github.com/niruxx/Athena/actions/workflows/build.yml"><img src="https://github.com/niruxx/Athena/actions/workflows/build.yml/badge.svg" alt="Build and test"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/screenshots/home.png">
    <img src="docs/images/tour.webp" alt="A short tour of Athena: first-run setup, Home, Discover, searching every source, and a full system update" width="92%">
  </picture>
</p>

> [!NOTE]
> Athena 5 has a new interface built with **Qt 6 and Kirigami**, replacing GTK 4. It's a release candidate: real installs, updates and removals pass on Arch and Fedora in containers, but it needs more use on real desktops. See [FEATURE_PARITY.md](FEATURE_PARITY.md).

## Screenshots

<table>
<tr>
<td width="50%" valign="top"><img src="docs/screenshots/home.png" alt="Software Home, with a featured application and categories"><br><sub><b>Home</b>: featured, suggested and recently updated applications</sub></td>
<td width="50%" valign="top"><img src="docs/screenshots/discover.png" alt="Discover, a grid of applications with categories"><br><sub><b>Discover</b>: every catalog in one grid</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/screenshots/updates.png" alt="Updates with an inspector"><br><sub><b>Updates</b>: every source, with sizes and release notes</sub></td>
<td width="50%" valign="top"><img src="docs/screenshots/confirm.png" alt="Confirmation listing the packages a system update changes"><br><sub><b>See before you commit</b>: what changes, before it runs</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/screenshots/terminal.png" alt="A completed system update, listing the updated packages"><br><sub><b>Watch it happen</b>: progress, then the result</sub></td>
<td width="50%" valign="top"><img src="docs/screenshots/aur-review.png" alt="Mandatory AUR build-file review"><br><sub><b>AUR review</b>: risky lines are pointed out</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/screenshots/installed.png" alt="Installed packages"><br><sub><b>Installed</b>: everything on your system</sub></td>
<td width="50%" valign="top"><img src="docs/screenshots/search.png" alt="Search results from several sources"><br><sub><b>Search</b>: every source at once</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/screenshots/repositories.png" alt="Repositories with on/off switches"><br><sub><b>Repositories</b>: switch them on or off</sub></td>
<td width="50%" valign="top"><img src="docs/screenshots/setup.png" alt="First-run setup"><br><sub><b>First-run setup</b>: pick your sources and go</sub></td>
</tr>
</table>

<p align="center"><img src="docs/screenshots/narrow.png" alt="Athena in a narrow window, with the sidebar folded to icons" width="42%"> <img src="docs/screenshots/narrow-discover.png" alt="Discover in a narrow window" width="42%"><br><sub>The sidebar folds to icons in narrow windows</sub></p>

<sub>Package lists in these pictures are examples.</sub>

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

## Install

Download a file from the [latest release](https://github.com/niruxx/Athena/releases/latest). All are for x86_64.

| System | File | Command |
| --- | --- | --- |
| Arch Linux | `.pkg.tar.zst` | `sudo pacman -U athena-*.pkg.tar.zst` |
| Fedora 45 | `.rpm` | `sudo dnf install ./athena-*.rpm` |
| Others with glibc 2.41 or newer | `.AppImage` | `chmod +x Athena-*.AppImage && ./Athena-*.AppImage` |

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

The tests never touch your packages: they run against [fake package managers](docs/qt-migration.md#tests), or in [throwaway containers](docs/qt-migration.md#real-packages).

`cargo run -p athena-core --example probe` prints what each backend sees on your system (installed counts, updates, a test search, repositories) without changing anything.

### Packages

Each distribution's package is built in a container of that distribution, so it links against its own Qt:

```bash
packaging/arch/build-in-podman.sh     # dist-arch/athena-….pkg.tar.zst
packaging/fedora/build-in-podman.sh   # dist-fedora/athena-….rpm
packaging/appimage/build-in-podman.sh # dist-appimage/Athena-….AppImage
```

These need [podman](https://podman.io/). CI builds all three on every push. The AppImage is built on Debian 13 and needs glibc 2.41 or newer: Debian 13, Ubuntu 25.04, Fedora 42, Arch, or later. Debian and Ubuntu packages are on hold.

## Privileges

Athena never asks for or stores your password. Changes to the system run through [`pkexec`](https://www.freedesktop.org/software/polkit/docs/latest/pkexec.1.html), so your desktop's own authentication dialog asks. Flatpak uses its own polkit integration the same way.

That dialog comes from a polkit authentication agent running in your session. Full desktops start one, but bare compositors (niri, Hyprland, sway) often don't. When none is running, Athena starts an installed one (polkit-gnome, polkit-kde, lxqt-policykit, and others). The packages depend on one so there's always an agent to start.

Searching, listing, and previews never need a password.

## Project layout

```
crates/athena-core    backends (pacman, DNF, APT, Flatpak, Snap, AUR), process running, polkit, parsers. No GUI
crates/athena-bridge  the service layer between the core and the interface
app/                  the Qt 6 / Kirigami application, its tests and translations
data/                 desktop entry, metadata and icons
packaging/            build script, PKGBUILD, Fedora and AppImage container builds (Debian's is on hold)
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
