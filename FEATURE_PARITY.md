# Feature parity: GTK 4 → Qt 6 / Kirigami

Inventory of everything the GTK frontend (`crates/athena`) does, taken from its source, and where each item stands in the Qt frontend (`app/`, `crates/athena-bridge`).

**Every feature is implemented, and all but one are verified.** Of 82 items, 78 are verified, 3 changed on purpose, and 1 (system snapshots) has only run against a fake Snapper.

“Test” means the interface was used against [fake package managers](docs/qt-migration.md#tests). “Real run” means [real pacman, DNF, Flatpak, polkit and AUR builds](docs/qt-migration.md#real-packages) in throwaway containers. Neither is the same as daily use on a desktop.

**Status**

| Mark | Meaning |
| --- | --- |
| ✅ | Implemented, and exercised by an automated test or a run of the application; the note says if a detail is left |
| 🟡 | Implemented; the note says what hasn't been exercised |
| 🔁 | Implemented with a deliberate change of behavior; see [Changes](#deliberate-changes) |

## Application shell

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| S1 | Sidebar destinations in sections; hidden when a source is absent | `window.rs` | ✅ | Every page is opened by a test; Snap on Debian |
| S2 | Updates badge | `window.rs` | ✅ | A dot when the sidebar is collapsed |
| S3 | Narrow windows | `window.rs` | ✅ | The sidebar collapses to icons instead of a separate pane. Reviewed at 700 and 900 px |
| S4 | Menu: reload, preferences, shortcuts, about | `window.rs` | ✅ | Now a menu bar |
| S5 | Shortcuts: Ctrl+F, Ctrl+R, Ctrl+, Ctrl+?, Ctrl+W, Ctrl+Q | `window.rs` | ✅ | Each one pressed by a test. New: Alt+1 to Alt+6, F5, Escape |
| S6 | New-release banner | `window.rs`, `releases.rs` | ✅ | Test, with a newer release than this one |
| S7 | "No package manager found" page | `window.rs` | ✅ | Test, with no package manager to find |
| S8 | Start page setting | `window.rs` | 🔁 | Default is now Home |
| S9 | Single instance; `--background`, `--updates` | `main.rs` | ✅ | A second launch hands over to the first and exits |
| S10 | `--execute-reviewed-aur` build runner | `main.rs` | ✅ | Part of the AUR review test |
| S11 | Notifications inside the window (toasts) | `context.rs` | ✅ | |
| S12 | gettext translations, Spanish catalog | `i18n.rs`, `po/` | ✅ | Spanish shows. A third of it is translated, as in the GTK version (265 of 798 messages); the rest is in English |

## Store

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| D1 | AppStream catalog, one entry per app across sources | `discover.rs` | ✅ | |
| D2 | Categories | `discover.rs` | ✅ | On Home as buttons, on Discover as a filter |
| D3 | Search, source, installed, repository, architecture filters | `discover.rs` | ✅ | Filter logic has unit tests |
| D4 | Size, version and installed indicators | `discover.rs` | ✅ | |
| D5 | "Install catalog support" when there is no catalog | `discover.rs` | ✅ | Real run, Arch and Fedora. The applications now appear without a restart |
| D6 | Search every source at once, ranked, late results dropped | `search.rs` | ✅ | |
| D7 | Provides / requires capability queries | `search.rs` | ✅ | Real run, Arch and Fedora. New: Provides works with pacman, and “Required by” for packages that aren't installed |
| D8 | Search suggestions | `search.rs` | ✅ | Test. Matching applications from the catalog, under the search field |
| D9 | Package groups: list, filter, search | `groups.rs` | ✅ | Under Search and the Packages menu |
| D10 | Group page: N of M installed, install missing, remove installed, selected members | `groups.rs` | ✅ | Real run, Arch and Fedora: a group's missing packages installed, then removed again. The buttons have a test |
| D11 | Dashboard: updates and totals per source, cache size, latest snapshot, recent activity, news | `home.rs` | ✅ | The lower half of Home |

## Details

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| P1 | Description, versions, architecture, size, repository, homepage | `details.rs` | ✅ | New: license, dependencies, download size, release notes |
| P2 | Source picker across backends, remotes, branches, `-bin` variants | `details.rs` | ✅ | Tests: another branch, and the AUR instead of pacman. Real run: the chosen Flatpak branch is what gets installed |
| P3 | Install, Update, Reinstall, Remove, Open | `details.rs` | ✅ | Tests, and real runs on Arch and Fedora. Open has not been run |
| P4 | Cached screenshots | `details.rs`, `media.rs` | ✅ | |
| P5 | Flatpak sandbox summary with broad access highlighted | `details.rs` | ✅ | |
| P6 | pacman: other versions from cache and Arch Linux Archive | `versions.rs` | ✅ | Real run on Arch: an older version from the archive, then back with a full update. The dialog has a test |
| P7 | View build files (Arch and AUR) without running them | `arch.rs` | ✅ | |
| P8 | Manage Snap / Edit Permissions links | `details.rs` | ✅ | Test |
| P9 | Flatpak installation, branch and architecture kept bound to the action | `actions.rs` | ✅ | Unit tests in `athena-core` |

## Management

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| M1 | Installed list, AUR packages not listed twice | `installed.rs` | ✅ | |
| M2 | Text, source, group, apps-only filters; hidden count | `installed.rs` | ✅ | |
| M3 | Remove all installed in group | `installed.rs` | ✅ | Test |
| M4 | Multi-selection: install, remove, update, download | `package_list.rs` | 🔁 | Ordinary selection on Installed; see below |
| M5 | Row menu: details, install from, download, update, reinstall, remove, select | `package_list.rs` | ✅ | Test. Same entries plus Copy Name |
| M6 | Architecture, size, compact row options | `package_list.rs` | ✅ | |
| M7 | Updates by source, update one / source / everything | `updates.rs` | 🔁 | A pacman update is always the whole system |
| M8 | Select updates: update, remove, download | `updates.rs` | ✅ | |
| M9 | History: merged timeline and raw log per source | `history.rs` | ✅ | |

## Transactions

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| T1 | Confirmation with the resolved plan | `actions.rs` | ✅ | Also lists the exact commands |
| T2 | Live log, progress, current step, plain-language failures | `terminal.rs` | ✅ | Real pacman, DNF, Flatpak and makepkg too |
| T3 | Batches across sources, in order, stopping at the first failure | `actions.rs` | ✅ | New: Stop After This Step |
| T4 | One snapshot before a batch; refuses when no provider exists | `terminal.rs` | ✅ | Tests with a fake Snapper: one snapshot for a batch and its AUR part, a refusal without a provider. See U8 |
| T5 | Arch news gate before full updates | `arch.rs` | ✅ | |
| T6 | Mandatory AUR review: every file, editable, risk lines, diff, dependencies | `aur_review.rs` | ✅ | A test edits, reviews, approves and builds, and checks that the edited text is what gets built. Real builds: see A4 |
| T7 | AUR review follows the other sources in "update everything" | `actions.rs` | ✅ | Test, as one batch |
| T8 | Offer to install AUR build tools | `aur_review.rs` | ✅ | Test, and a real run on Arch |
| T9 | Download to a folder, with or without dependencies | `actions.rs` | ✅ | Real run, Arch and Fedora, with and without dependencies |
| T10 | Skip confirmations; close on success; transaction log file | `settings.rs` | ✅ | Test. The AUR review still appears |
| T11 | pkexec only for the commands that need it; agent started if missing | `athena-core` | ✅ | Real polkit on Arch and Fedora: right password, wrong password, and no agent. A desktop's own password window hasn't been tried, nor has starting a missing agent |

## Sources

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| R1 | Repositories and remotes on/off | `repositories.rs` | ✅ | Real run, Arch and Fedora, and Flatpak remotes |
| R2 | Add a repository (including COPR) | `repositories.rs` | ✅ | Real run, Arch and Fedora, including a COPR |
| R3 | Update package lists | `repositories.rs` | ✅ | Real run, Arch and Fedora |
| F1 | Flatpak apps, data sizes, overrides, leftovers | `flatpak.rs` | ✅ | |
| F2 | Open and clear app data, remove leftovers | `flatpak.rs` | ✅ | Real run and test. Opening the folder has not been clicked |
| F3 | Permission switches, including unknown ones Flatpak reports | `permissions.rs` | ✅ | A test checks that a change stays in the user's own overrides |
| F4 | Folders, D-Bus names, environment: grant and revoke | `permissions.rs` | ✅ | Real run: every kind granted and revoked. The form has a test |
| F5 | Reset overrides | `permissions.rs` | ✅ | |
| N1 | Snap list, channel, revert, enable, disable | `snap.rs` | ✅ | Updating and switching channel have a test with a fake `snap`; the others share its code. Never run against snapd |
| N2 | Snap interfaces: connect, disconnect; confinement note; raw info | `snap.rs` | ✅ | As N1 |
| A1 | Rank mirrors with preview and backup | `arch.rs` | ✅ | Real run on Arch: ranked, previewed, backed up and saved |
| A2 | DNF fastest mirror | `arch.rs` | ✅ | Real run on Fedora |
| A3 | Build file viewer by name | `arch.rs` | ✅ | |
| A4 | paru / yay install, update, remove | `arch.rs` | ✅ | Real run on Arch: `yay` built from source and `paru-bin`, both installed and removed. Updating one uses the same review and build, and has not been run |
| W1 | Distribution news: search, unread, mark read, reader | `news.rs` | ✅ | |

## Tools

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| U1 | Package cache cleanup | `tools.rs` | ✅ | Real run, Arch and Fedora, and a test of the page |
| U2 | Unused dependencies with preview | `tools.rs` | ✅ | Real run, Arch and Fedora, and a test of the page |
| U3 | User files: inventory, preview, delete; changed files refused | `tools.rs` | ✅ | A test deletes a listed file, and checks that one changed since is refused |
| U4 | Backup: choose folders, compressed or plain, app list included | `tools.rs` | ✅ | Test: compressed and plain |
| U5 | Restore with full preview | `tools.rs` | ✅ | Test |
| U6 | Install apps from a backup | `tools.rs` | ✅ | Test |
| U7 | Export / import package list, pick missing | `tools.rs` | ✅ | Test: export, remove one, import finds it. Installing the result: U6 |
| U8 | Snapshots: list, take, delete, rollback, undo, restore | `tools.rs` | 🟡 | Tests with a fake Snapper: take, list, undo, roll back, delete. **Never run against a real Snapper or Timeshift**, which need a Btrfs or LVM system |

## Settings and background

| ID | Feature | GTK source | Status | Notes |
| --- | --- | --- | --- | --- |
| C1 | All stored preferences | `settings.rs` | ✅ | Imported once from GSettings, which stays as it was. `hide-groups` is kept but, as before, nothing uses it |
| C2 | Install or remove Flatpak / Snap support | `settings.rs` | ✅ | Real run: Flatpak on both, Snap on Fedora |
| C3 | First-run setup, and running it again | `setup.rs` | ✅ | |
| C4 | Report an issue | `settings.rs` | ✅ | |
| B1 | Background checks with portal consent and login startup | `background.rs` | ✅ | Tested with a fake portal: allowed, denied, cancelled |
| B2 | Update notification, only when the set changes | `background.rs` | ✅ | Test |
| B3 | Tray: Open, Update, Quit | `tray.rs` | ✅ | Test: the tray item appears. Its menu has not been clicked |

## Deliberate changes

Package management:

- **pacman updates are always complete.** Choosing one pacman package updates the whole system, and the confirmation says so. pacman packages are checked and unchecked together. Arch doesn't support partial upgrades.
- **pacman won't reinstall a package that has a pending update.** That would install the new version alone, which is a partial upgrade.
- **Installing from pacman with updates pending shows a warning.** It isn't blocked.
- **"Stop After This Step" instead of killing.** Between steps a transaction can stop safely. A running package manager is never killed, and the window can't close until it has finished.
- **A command that fails without a message is a failure.**

Interface:

- **Installed uses ordinary selection.** The GTK version selected packages the other way round in one mode.
- **The start page is Home by default.** It holds the application collections and the old dashboard. An imported setting is kept.
- **The window keeps the desktop's title bar,** with the menu row below it. The mock-up joined the two, which needs client-side decorations.
- **"Suggested applications", not "Popular".** No source reports popularity. It's a fixed list, and the featured application changes daily.
- **"Recently updated", not "Recently added".** Catalogs only say when a release came out.
- **Settings are in `athenarc`.** GSettings values are copied once and left alone, so the GTK version still works with its own.

## Found by the real runs

These also affect the GTK version. They are fixed in the code both share, except where noted.

- **No AUR package could be installed.** After building, Athena read the package's name with an option pacman doesn't have.
- **Fedora's applications never appeared in Discover.** Its catalog uses an older name for them.
- **Downloading failed on Arch.** pacman now downloads as its own user, who can't write to your folders. Files go through pacman's cache and are copied from there.
- **“Packages Only” downloaded dependencies too** on Arch.
- **New catalog data only appeared after a restart** (Qt version).
- **After leaving an AUR review, the next transaction ran without its snapshot** (Qt version).
- **An AUR review that followed another window didn't get the keyboard** (Qt version).

## Not done

- **The AppImage is still the GTK version.** It is built on Ubuntu 24.04, which has no KDE Frameworks 6. A Qt AppImage needs a newer base.
- **Debian and Ubuntu packages are on hold.** The Qt version passed its tests on Debian 13. Ubuntu 24.04 can't run it, for the same reason as the AppImage.
- **Not tried on GNOME, niri or Hyprland.** It has run on X11 and on a virtual KWin Wayland session. Nothing in it needs Plasma's shell.
- **Not tried with a screen reader.** A test checks that every control has a name. With Qt 6.8 (Debian 13), Qt's own text buttons don't report theirs.
- **`crates/athena` (GTK) is still here.** It should go once the Qt version has been used on real systems.
