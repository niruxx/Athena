import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    title: i18nc("@title", "Installed")
    iconName: "view-list-details"
    subtitle: packages.count === Store.installed.count ? i18np("%1 package", "%1 packages", packages.count) : i18n("%1 of %2 packages", packages.count, Store.installed.count)
    status: Store.installed.checkedCount > 0 ? i18np("%1 package selected", "%1 packages selected", Store.installed.checkedCount) : ""

    function find() { search.forceActiveFocus(); }

    actions: ToolbarButton {
        text: i18nc("@action:button", "Reload")
        icon.name: "view-refresh"
        enabled: !Store.installedLoading
        onClicked: Store.reload()
    }

    RecordFilter {
        id: packages
        sourceModel: Store.installed
        sortKey: "title"
        text: search.text
        source: sources.source
        appsOnly: apps.checked
        group: groups.members ?? ({})
    }

    RowLayout {
        Layout.fillWidth: true
        Kirigami.SearchField {
            id: search
            focus: true
            placeholderText: i18n("Filter installed software…")
            focusSequence: ""
            Keys.onDownPressed: table.forceActiveFocus()
            Layout.fillWidth: true
        }
        SourceCombo {
            id: sources
            onChosen: chosen => source = chosen
        }
        GroupCombo { id: groups }
        QQC2.CheckBox {
            id: apps
            text: i18nc("@option:check", "Apps only")
        }
    }
    RowLayout {
        visible: groups.members !== null || (apps.checked && packages.hiddenByAppsOnly > 0)
        Layout.fillWidth: true
        QQC2.Button {
            visible: groups.members !== null
            text: i18nc("@action:button", "Remove All Installed in Group…")
            icon.name: "edit-delete"
            enabled: groups.members !== null && inGroup.count > 0
            onClicked: Transactions.perform("remove", Array.from({length: inGroup.count}, (_, i) => inGroup.get(i)))
        }
        // The whole group, whatever the other filters hide.
        RecordFilter {
            id: inGroup
            sourceModel: Store.installed
            group: groups.members ?? ({source: -2, names: []})
        }
        QQC2.Button {
            visible: apps.checked && packages.hiddenByAppsOnly > 0
            flat: true
            text: i18np("Show all (%1 hidden by “Apps only”)", "Show all (%1 hidden by “Apps only”)", packages.hiddenByAppsOnly)
            onClicked: apps.checked = false
        }
    }
    SelectionBar {
        model: Store.installed
        canInstall: false
    }
    RowLayout {
        visible: packages.count > 0
        spacing: Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        Layout.fillHeight: true
        PackageTable {
            id: table
            filter: packages
            columns: [
                {key: "title", title: i18nc("@title:column", "Package")},
                {key: "installedVersion", title: i18nc("@title:column", "Version"), width: 9, minimum: 30},
                {key: "availableVersion", title: i18nc("@title:column", "Update"), width: 8, minimum: 44},
                {key: "source", title: i18nc("@title:column", "Source"), width: 5}
            ].concat(Settings.showArchitecture ? [{key: "architecture", title: i18nc("@title:column", "Architecture"), width: 6, minimum: 38}] : [])
             .concat(Settings.showSize ? [{key: "sizeBytes", title: i18nc("@title:column", "Size"), width: 5, minimum: 34, display: "size"}] : [])
            onActivated: record => Nav.details(record)
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        PackageInspector {
            visible: root.width > Kirigami.Units.gridUnit * 54
            record: table.currentRecord
            Layout.preferredWidth: Style.inspectorWidth
            Layout.fillHeight: true

            QQC2.Button {
                text: i18nc("@action:button", "Open")
                icon.name: "media-playback-start"
                visible: DesktopIndex.revision >= 0 && table.currentRecord !== null && DesktopIndex.canOpen(table.currentRecord.name)
                onClicked: DesktopIndex.open(table.currentRecord.name)
            }
            QQC2.Button {
                text: i18nc("@action:button", "Details")
                icon.name: "documentinfo"
                enabled: table.currentRecord !== null
                onClicked: Nav.details(table.currentRecord)
            }
            QQC2.Button {
                text: i18nc("@action:button", "Remove…")
                icon.name: "edit-delete"
                enabled: table.currentRecord !== null && !Transactions.running
                onClicked: Transactions.perform("remove", [table.currentRecord])
            }
        }
    }
    LoadingState {
        visible: Store.installed.count === 0 && Store.installedLoading
        text: i18n("Loading installed packages…")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: packages.count === 0 && !(Store.installed.count === 0 && Store.installedLoading)
        iconName: "edit-none"
        text: i18n("No matches")
        explanation: i18n("Try another source, group, or search term.")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
