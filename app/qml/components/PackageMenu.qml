import QtQuick
import QtQuick.Controls as QQC2
import io.github.niruxx.athena

// What can be done with one package.
QQC2.Menu {
    id: root

    property var record: ({})
    property RecordModel model: null
    readonly property bool installed: record.installed ?? false
    readonly property bool hasUpdate: installed && Object.keys(Store.updateFor(record.source ?? -1, record.name ?? "")).length > 0

    readonly property bool selected: model !== null && model.checkedCount > 0 && model.checkedRecords().some(other => other.key === record.key)

    function show(record: var) {
        root.record = record;
        popup();
    }

    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Details")
        icon.name: "documentinfo"
        onTriggered: Nav.details(root.record)
    }
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Open")
        icon.name: "media-playback-start"
        enabled: root.installed && DesktopIndex.canOpen(root.record.name)
        onTriggered: DesktopIndex.open(root.record.name)
    }
    QQC2.MenuSeparator {}
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Install…")
        icon.name: "download"
        enabled: !root.installed
        onTriggered: Transactions.perform("install", [root.record])
    }
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Install From…")
        icon.name: "folder-download"
        enabled: !root.installed
        // The details page lists every source.
        onTriggered: Nav.details(root.record)
    }
    QQC2.MenuItem {
        text: root.record.sourceKey === "pacman" ? i18nc("@action:inmenu pacman can't update single packages", "Update System…") : i18nc("@action:inmenu", "Update…")
        icon.name: "system-software-update"
        enabled: root.hasUpdate
        onTriggered: Transactions.perform("update", [root.record])
    }
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Reinstall…")
        icon.name: "view-refresh"
        enabled: root.installed
        onTriggered: Transactions.perform("reinstall", [root.record])
    }
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Download…")
        icon.name: "document-save"
        onTriggered: Nav.dialog("DownloadDialog", {records: [root.record]})
    }
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Remove…")
        icon.name: "edit-delete"
        enabled: root.installed
        onTriggered: Transactions.perform("remove", [root.record])
    }
    QQC2.MenuSeparator {}
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Copy Name")
        icon.name: "edit-copy"
        onTriggered: Store.copy(root.record.name)
    }
    QQC2.MenuItem {
        text: root.selected ? i18nc("@action:inmenu", "Deselect") : i18nc("@action:inmenu", "Select")
        icon.name: "edit-select"
        enabled: root.model !== null
        onTriggered: root.model.setChecked(root.record.key, !root.selected)
    }
    QQC2.MenuItem {
        text: i18nc("@action:inmenu", "Clear All Selected")
        icon.name: "edit-select-none"
        enabled: root.model !== null && root.model.checkedCount > 0
        onTriggered: root.model.clearChecked()
    }
}
