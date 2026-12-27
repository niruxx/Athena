import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    readonly property int count: Store.updates.count
    readonly property bool hasPacman: Store.sourceIndex("pacman") >= 0

    title: i18nc("@title", "Updates")
    iconName: "update-none"
    subtitle: Store.updatesLoading && count === 0 ? i18n("Checking for updates…") : count === 0 ? i18n("Everything is up to date") : i18np("%1 update available", "%1 updates available", count)
    status: Store.updates.checkedCount === 0 ? ""
        : i18nc("selection | size", "%1  |  %2", i18np("%1 package selected", "%1 packages selected", Store.updates.checkedCount),
            Store.updates.checkedBytes > 0 ? i18n("Total download: %1", Store.formatBytes(Store.updates.checkedBytes)) : i18n("Download size unknown"))

    function reload() { Store.loadUpdates(); }

    actions: [
        QQC2.Button {
            display: root.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextBesideIcon
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: root.narrow && hovered
            text: i18nc("@action:button", "Check for Updates")
            icon.name: "view-refresh"
            enabled: !Store.updatesLoading
            onClicked: Store.loadUpdates()
        },
        QQC2.Button {
            display: root.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextBesideIcon
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: root.narrow && hovered
            text: i18nc("@action:button", "Update Everything")
            icon.name: "update-none"
            enabled: root.count > 0 && !Transactions.running
            onClicked: Transactions.updateAll()
        },
        AccentButton {
            text: i18nc("@action:button", "Update Selected")
            icon.name: "download"
            enabled: Store.updates.checkedCount > 0 && !Transactions.running
            onClicked: Transactions.perform("update", Store.updates.checkedRecords())
        }
    ]

    RecordFilter {
        id: updates
        sourceModel: Store.updates
        sortKey: "title"
        source: sources.source
        kind: kinds.current
        text: search.text
    }
    function find() { search.forceActiveFocus(); }

    Flow {
        visible: root.count > 0
        spacing: Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        SourceCombo {
            id: sources
            onChosen: chosen => source = chosen
        }
        QQC2.CheckBox {
            height: sources.height
            text: i18nc("@option:check", "Select all")
            checked: updates.allChecked
            onToggled: {
                updates.checkAll(checked);
                checked = Qt.binding(() => updates.allChecked);
            }
        }
        SegmentedControl {
            id: kinds
            visible: Store.sourceIndex("flatpak") >= 0
            options: [{key: "", label: i18n("All Updates")}, {key: "system", label: i18n("System Packages")}, {key: "flatpak", label: i18n("Flatpak")}]
            onChosen: key => current = key
        }
        QQC2.Button {
            visible: Store.updates.checkedCount > 0
            text: i18nc("@action:button", "Download…")
            icon.name: "document-save"
            onClicked: Nav.dialog("DownloadDialog", {records: Store.updates.checkedRecords()})
        }
        QQC2.Button {
            visible: Store.updates.checkedCount > 0
            text: i18nc("@action:button", "Remove…")
            icon.name: "edit-delete"
            enabled: !Transactions.running
            onClicked: Transactions.perform("remove", Store.updates.checkedRecords())
        }
        Kirigami.SearchField {
            id: search
            placeholderText: i18n("Filter updates…")
            focusSequence: ""
            width: Kirigami.Units.gridUnit * 11
        }
    }
    QQC2.Label {
        visible: root.count > 0 && root.hasPacman
        text: i18n("pacman packages are selected together: Arch Linux only supports updating the whole system at once.")
        color: Kirigami.Theme.disabledTextColor
        font: Kirigami.Theme.smallFont
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    RowLayout {
        visible: updates.count > 0
        spacing: Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        Layout.fillHeight: true
        PackageTable {
            id: table
            focus: true
            filter: updates
            currentIndex: 0
            columns: [
                {key: "title", title: i18nc("@title:column", "Package")},
                {key: "installedVersion", title: i18nc("@title:column", "Installed version"), width: 9, minimum: 44},
                {key: "availableVersion", title: i18nc("@title:column", "New version"), width: 9, minimum: 26},
                {key: "source", title: i18nc("@title:column", "Source"), width: 5},
                {key: "downloadBytes", title: i18nc("@title:column", "Download size"), width: 7.5, minimum: 34, display: "downloadSize"}
            ]
            onActivated: record => Nav.details(record)
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        PackageInspector {
            visible: root.width > Kirigami.Units.gridUnit * 50
            record: table.currentRecord
            update: true
            Layout.preferredWidth: Style.inspectorWidth
            Layout.fillHeight: true
            QQC2.Button {
                readonly property bool pacman: table.currentRecord?.sourceKey === "pacman"
                text: pacman ? i18nc("@action:button", "Update System…") : i18nc("@action:button", "Update…")
                icon.name: "download"
                enabled: table.currentRecord !== null && !Transactions.running
                onClicked: Transactions.perform("update", [table.currentRecord])
            }
            QQC2.Button {
                text: i18nc("@action:button", "Details")
                icon.name: "documentinfo"
                enabled: table.currentRecord !== null
                onClicked: Nav.details(table.currentRecord)
            }
        }
    }
    LoadingState {
        visible: root.count === 0 && Store.updatesLoading
        text: i18n("Checking for updates…")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: updates.count === 0 && !(root.count === 0 && Store.updatesLoading)
        iconName: root.count === 0 ? "checkmark" : "edit-none"
        text: root.count === 0 ? i18n("Everything is up to date") : i18n("No updates match")
        explanation: root.count === 0 ? "" : i18n("Try another source or filter.")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
