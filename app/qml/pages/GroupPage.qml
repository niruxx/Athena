import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    required property int source
    required property string id
    property bool meta: false
    readonly property var members: Array.from(group.value?.packages ?? [])

    iconName: "folder"
    subtitle: group.loaded ? i18nc("n of m installed · source", "%1 of %2 installed · %3", members.filter(p => p.installed).length, members.length, Store.sourceLabel(source)) : ""
    status: packages.checkedCount > 0 ? i18np("%1 package selected", "%1 packages selected", packages.checkedCount) : ""

    function find() { search.forceActiveFocus(); }
    function reload() { group.load("group", {source: root.source, id: root.id, meta: root.meta}); }
    function records(installed: bool): var {
        return Array.from(all).filter(r => r.installed === installed);
    }
    property var all: []
    Component.onCompleted: reload()
    Connections {
        target: Store
        function onPackagesChanged() { root.reload(); }
    }
    Request {
        id: group
        onDone: {
            const key = Store.sources[root.source].key;
            root.all = root.members.map(p => ({key: p.name, source: root.source, sourceKey: key, name: p.name, title: p.name, installed: p.installed, summary: p.installed ? i18n("Installed") : i18n("Not installed")}));
            packages.fill(root.all);
        }
    }
    actions: [
        QQC2.Button {
            text: i18nc("@action:button", "Install Missing…")
            icon.name: "download"
            enabled: root.records(false).length > 0 && !Transactions.running
            onClicked: Transactions.perform("install", root.records(false))
        },
        QQC2.Button {
            text: i18nc("@action:button", "Remove All Installed…")
            icon.name: "edit-delete"
            enabled: root.records(true).length > 0 && !Transactions.running
            onClicked: Transactions.perform("remove", root.records(true))
        }
    ]
    RecordModel { id: packages }
    RecordFilter {
        id: filter
        sourceModel: packages
        text: search.text
        state: state.current
        sortKey: "title"
    }

    QQC2.Label {
        visible: text !== ""
        text: group.value?.description ?? ""
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    RowLayout {
        Layout.fillWidth: true
        Kirigami.SearchField {
            id: search
            focus: true
            focusSequence: ""
            placeholderText: i18n("Search within group…")
            Layout.fillWidth: true
        }
        SegmentedControl {
            id: state
            options: [{key: "", label: i18n("All")}, {key: "installed", label: i18n("Installed")}, {key: "available", label: i18n("Not Installed")}]
            onChosen: key => current = key
        }
    }
    SelectionBar { model: packages }
    PackageTable {
        visible: group.loaded && group.error === ""
        filter: filter
        columns: [{key: "title", title: i18nc("@title:column", "Package")}, {key: "summary", title: i18nc("@title:column", "State"), width: 8}]
        onActivated: record => Nav.details(Object.assign({}, record, {summary: ""}))
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    LoadingState {
        visible: group.loading && !group.loaded
        text: i18n("Loading group…")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: group.error !== ""
        iconName: "data-error"
        text: i18n("This group couldn't be loaded")
        explanation: group.error
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
