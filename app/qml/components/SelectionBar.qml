import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Actions for the checked packages of a list.
RowLayout {
    id: root

    required property RecordModel model
    property bool canInstall: true
    readonly property var records: model.checkedCount > 0 ? model.checkedRecords() : []
    readonly property var installed: records.filter(r => r.installed)
    readonly property var missing: records.filter(r => !r.installed)
    readonly property var updatable: installed.filter(r => Object.keys(Store.updateFor(r.source, r.name)).length > 0)

    // Hidden pages' bars mustn't answer the shortcut.
    Shortcut {
        sequence: "Ctrl+Shift+A"
        enabled: root.visible
        onActivated: root.model.clearChecked()
    }

    visible: model.checkedCount > 0
    spacing: Kirigami.Units.smallSpacing
    Layout.fillWidth: true

    QQC2.Label {
        text: i18np("%1 package selected", "%1 packages selected", root.model.checkedCount)
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    QQC2.Button {
        visible: root.canInstall
        text: i18nc("@action:button", "Install")
        icon.name: "download"
        enabled: root.missing.length > 0
        onClicked: Transactions.perform("install", root.missing)
    }
    QQC2.Button {
        text: i18nc("@action:button", "Update")
        icon.name: "system-software-update"
        enabled: root.updatable.length > 0
        onClicked: Transactions.perform("update", root.updatable)
    }
    QQC2.Button {
        text: i18nc("@action:button", "Download…")
        icon.name: "document-save"
        onClicked: Nav.dialog("DownloadDialog", {records: root.records})
    }
    QQC2.Button {
        text: i18nc("@action:button", "Remove…")
        icon.name: "edit-delete"
        enabled: root.installed.length > 0
        onClicked: Transactions.perform("remove", root.installed)
    }
    QQC2.Button {
        text: i18nc("@action:button", "Clear All Selected")
        icon.name: "edit-select-none"
        // Beside the others, there's no room for its label in a narrow window.
        display: root.width > Kirigami.Units.gridUnit * 40 ? QQC2.AbstractButton.TextBesideIcon : QQC2.AbstractButton.IconOnly
        Accessible.name: text
        QQC2.ToolTip.text: i18nc("@info:tooltip action, shortcut", "%1 (%2)", text, "Ctrl+Shift+A")
        QQC2.ToolTip.visible: hovered
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        onClicked: root.model.clearChecked()
    }
}
