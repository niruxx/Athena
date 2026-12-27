import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    signal reloading()
    readonly property var managers: Array.from(Store.sources).filter(source => !["aur", "snap"].includes(source.key))

    title: i18nc("@title", "Free Up Space")
    iconName: "edit-clear-all"
    function reload() {
        areas.load("user_areas");
        reloading();
    }
    Component.onCompleted: areas.load("user_areas")
    Connections {
        target: Transactions
        function onFinished() { root.reload(); }
    }
    actions: ToolbarButton {
        text: i18nc("@action:button", "Reload")
        icon.name: "view-refresh"
        onClicked: root.reload()
    }
    Request { id: areas }
    Request {
        id: remove
        onDone: count => {
            Store.toast(i18np("Deleted %1 file.", "Deleted %1 files.", count));
            root.reload();
        }
        onFailed: error => {
            Store.toast(error);
            root.reload();
        }
    }

    Section {
        title: i18n("Packages")
        description: i18n("Cache sizes are upper bounds: retained versions and unreadable files affect how much is freed. pacman keeps cached versions its cleanup policy still needs.")
        Repeater {
            model: root.managers.filter(source => source.native)
            SectionRow {
                id: cacheRow
                required property var modelData
                title: i18n("%1 cache", modelData.name)
                subtitle: cache.loading ? i18n("Calculating…") : cache.error || (cache.value ? cache.value.size + " · " + i18np("%1 unreadable path", "%1 unreadable paths", cache.value.errors) : i18n("Nothing to clean"))
                iconName: "package-x-generic"
                Component.onCompleted: cache.load("cleanup_packages", {source: modelData.source})
                Request { id: cache }
                Connections {
                    target: root
                    function onReloading() { cache.load("cleanup_packages", {source: cacheRow.modelData.source}); }
                }
                QQC2.Button {
                    text: i18nc("@action:button", "Clean…")
                    enabled: Boolean(cache.value) && !cache.loading && !Transactions.running
                    onClicked: {
                        const plan = cache.value;
                        Nav.preview(i18n("Clean package cache?"), i18n("Up to %1 of cached downloads. Installed packages stay installed.", plan.size) + "\n\n" + Array.from(plan.commands).join("\n"),
                            i18nc("@action:button", "Clean"), () => Transactions.runPlan(plan, i18n("Clean package cache"), "", true, true));
                    }
                }
            }
        }
        Repeater {
            model: root.managers
            SectionRow {
                id: unusedRow
                required property var modelData
                title: i18n("%1 unused dependencies", modelData.name)
                subtitle: i18n("Lists the packages before removing anything.")
                iconName: "edit-clear"
                Request {
                    id: unused
                    onDone: plan => {
                        const title = i18n("Remove unused dependencies?");
                        const verb = i18nc("@action:button", "Remove");
                        const remove = () => Transactions.runPlan(plan, i18n("Remove unused dependencies"), "", true, true);
                        // No list: the package manager's own words.
                        const changes = plan.changes ? Array.from(plan.changes) : null;
                        if (!changes) {
                            Nav.preview(title, plan.preview, verb, remove);
                        } else if (changes.length === 0) {
                            Store.toast(i18n("There are no unused dependencies."));
                        } else {
                            Nav.previewChanges(title, changes, verb, remove);
                        }
                    }
                    onFailed: error => Store.toast(error)
                }
                QQC2.Button {
                    text: unused.loading ? i18n("Checking…") : i18nc("@action:button", "Inspect…")
                    enabled: !unused.loading && !Transactions.running
                    onClicked: unused.load("unused", {source: unusedRow.modelData.source})
                }
            }
        }
    }
    component Areas: Repeater {
        SectionRow {
            id: area
            required property var modelData
            title: modelData.title
            subtitle: [modelData.size, i18np("%1 file", "%1 files", modelData.count), i18np("%1 unreadable path", "%1 unreadable paths", modelData.errors)].join(" · ")
            iconName: "folder"
            Request {
                id: files
                onDone: list => Nav.preview(i18n("Permanently delete these files?"),
                    [area.modelData.title, i18np("%1 file, %2", "%1 files, %2", area.modelData.count, area.modelData.size), "", Array.from(list).join("\n"), "", i18n("Files changed after this preview are refused. Empty directories are left in place.")].join("\n"),
                    i18nc("@action:button", "Delete"), () => remove.load("area_delete", {token: area.modelData.token}))
                onFailed: error => Store.toast(error)
            }
            QQC2.Button {
                text: i18nc("@action:button", "Review…")
                enabled: area.modelData.count > 0 && !files.loading && !remove.loading
                onClicked: files.load("area_files", {token: area.modelData.token})
            }
        }
    }
    Section {
        title: i18n("Your files")
        description: i18n("Only regular files you own are included. Close apps first: caches may be in use. Temporary files must be older than seven days.")
        Areas { model: Array.from(areas.value ?? []).filter(area => !area.caution) }
        SectionRow { visible: !areas.loaded || areas.error !== ""; title: areas.error || i18n("Measuring…") }
    }
    Section {
        title: i18n("Worth a second look")
        description: i18n("Trash, history and recent-file lists may contain things you want to keep. Nothing is selected automatically.")
        Areas { model: Array.from(areas.value ?? []).filter(area => area.caution) }
    }
}
