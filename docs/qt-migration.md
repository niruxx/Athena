# Qt 6 / Kirigami migration

Written for people working on Athena. [FEATURE_PARITY.md](../FEATURE_PARITY.md) tracks each feature.

## Layers

```
app/qml            Presentation: Kirigami pages, dialogs, shared components
app/src            Application state in C++: models, transactions, settings, desktop integration
crates/athena-bridge   Service layer in Rust: requests in, JSON out; keeps every plan and command
crates/athena-core     Package providers, parsers, process running, polkit. No GUI
```

`athena-core` was already free of GUI code, so it stays. The migration only added to it: license, dependencies, download size, and release notes.

### Why C++ between Rust and QML

Plasma integration is C++ API: KConfig, KNotification, KStatusNotifierItem, KColorScheme, KIO. With cxx-qt each of those would need its own binding. A small C interface (`athena_call`, `athena_run`) needs none, and lets the service layer be tested with `cargo test` and no Qt.

### Commands never pass through QML

A request that would change the system returns a **token**, plus text describing the change. The commands stay in Rust. QML can ask to run token 12; it can't say what token 12 does.

## Rules

- Every provider call blocks, so it runs on a worker thread. Results return to the main thread; late results are dropped by generation number.
- Any pacman update runs `pacman -Syu`. The service layer enforces it, so no page can request a partial upgrade.
- The application never runs as root. Privileged commands go through `pkexec` one at a time.
- Colors come from `Kirigami.Theme`, sizes from `Kirigami.Units` and `Style.qml`. Pages don't define their own.
- Don't show metadata a source didn't report. A collection's title must say how it was chosen.

## Phases

1. Audit and feature inventory
2. Core additions and service layer
3. Shell, shared components, theme
4. Home, Discover, Search, details
5. Installed, Updates, transactions, AUR review
6. Repositories, Flatpak, Snap, build tools, tools, news
7. Notifications, tray, portal, settings import
8. Packaging, translations, tests
9. Remove `crates/athena` (GTK) after the Qt version has been validated on real systems

Phases 1 to 8 are done. Real transactions pass in containers. Phase 9 waits for use on real desktops.

## Tests

```
sh packaging/build.sh                              # builds, then runs everything
ctest --test-dir app/build -j 8 --output-on-failure
```

| Test | Covers |
| --- | --- |
| `cargo test -p athena-core -p athena-bridge` | Parsers, plans, and the rule against partial upgrades |
| `units` | Settings and their import, table filtering and sorting, desktop files |
| `transactions` | The exact commands each action runs; backup, export and cleanup in a throwaway home |
| `features` | Using each feature by clicking through it, and the commands that follow; snapshots around a batch |
| `nothingfound` | A system without any package manager |
| `pages0` to `pages3` | Every page and dialog opens without a warning and names its controls; shortcuts; AUR review |
| `background` | Portal consent, tray and notifications on a private bus |

No test can reach a real package manager. `app/tests/environment.h` sets a throwaway home and a `PATH` with only `app/tests/fakebin`, where one script stands in for pacman, pkexec, Flatpak, Snap, git and makepkg. It keeps its own package list and logs each call. Tests refuse to start if `pkexec` would resolve to anything else. Put text in the state folder's `fail` file to make matching calls fail.

If you add a command, make the fake refuse what the real tool refuses. A fake that accepted everything once hid that no AUR package could be installed.

`ATHENA_TEST_PICTURES=<folder>` makes `tst_features` save a picture of the window when a step fails.

Some tests depend on the system they run on. The AUR ones need Arch. The Snap ones need `/run/snapd.socket`, which `touch` can provide in a container.

Debian packages are on hold, but the code still works with Debian 13's Qt 6.8. That version differs from current Qt in ways that only show at run time:

- `IMPORTS org.kde.kirigami` in the QML module made `Settings` mean Kirigami's, so every preference was undefined.
- An alias to a property of a dialog's content item caused a binding loop, and the dialog never opened.
- `Kirigami.Theme.fixedWidthFont` doesn't exist there. Use `Store.fixedFont()`.

### Real packages

```
app/tests/system-test.sh arch
app/tests/system-test.sh fedora
```

This runs `tst_system` in a throwaway container, with real pacman or DNF, Flatpak, polkit and network. Run it before a release and after changing any command. It covers installing, reinstalling, removing, updates, downloads, groups, repositories, mirrors, cleanup, catalog and source support, Flatpak branches, permissions and data, AUR builds, and authorization with the right password, the wrong one, and no agent.

It needs podman and takes several minutes. `ATHENA_TEST_ONLY="downloads flatpaks"` runs only those steps. `tst_system` refuses to start outside a container.

Not covered: Snapper and Timeshift, snapd, and a desktop's own password window.

### Screenshots

`app/build/tests/athena_screenshots` drives the application and saves pictures:

```
mkdir -p /tmp/athena-fake
PATH=$PWD/app/tests/fakebin:$PATH ATHENA_FAKE_STATE=/tmp/athena-fake XDG_CONFIG_HOME=/tmp/athena-fake \
  app/build/tests/athena_screenshots /tmp 1366x850 page:updates check:linux shot:updates
```

Steps that change packages are refused without `ATHENA_FAKE_STATE`. The other pages still read the real system, so check pictures for your own data before publishing them.
