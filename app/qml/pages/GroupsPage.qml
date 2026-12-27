import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    property var groups: []
    property int waiting: 0
    readonly property var shown: groups.filter(g => (state.current === "" || g.installed === (state.current === "installed"))
        && (g.name + " " + g.description).toLowerCase().includes(search.text.trim().toLowerCase()))

    title: i18nc("@title", "Package Groups")
    iconName: "folder"
    subtitle: i18np("%1 group", "%1 groups", groups.length)

    function find() { search.forceActiveFocus(); }
    function reload() {
        groups = [];
        waiting = loaders.count;
        for (let i = 0; i < loaders.count; ++i) {
            loaders.objectAt(i).load("groups", {source: loaders.objectAt(i).modelData.source});
        }
    }
    Component.onCompleted: reload()
    Connections {
        target: Store
        function onPackagesChanged() { root.reload(); }
    }
    Instantiator {
        id: loaders
        model: Array.from(Store.sources).filter(source => source.native)
        delegate: Request {
            required property var modelData
            onDone: found => {
                root.waiting--;
                root.groups = root.groups.concat(Array.from(found)).sort((a, b) => b.installed - a.installed || a.name.localeCompare(b.name));
            }
            onFailed: error => {
                root.waiting--;
                Store.toast(error);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Kirigami.SearchField {
            id: search
            focus: true
            focusSequence: ""
            placeholderText: i18n("Filter groups…")
            Layout.fillWidth: true
        }
        SegmentedControl {
            id: state
            options: [{key: "", label: i18n("All Groups")}, {key: "installed", label: i18n("Installed")}, {key: "missing", label: i18n("Not Installed")}]
            onChosen: key => current = key
        }
    }
    Pane {
        visible: root.shown.length > 0
        clip: true
        Layout.fillWidth: true
        Layout.fillHeight: true
        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 1
            model: root.shown
            clip: true
            activeFocusOnTab: true
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            delegate: SectionRow {
                required property var modelData
                width: ListView.view.width - ListView.view.QQC2.ScrollBar.vertical.width
                title: modelData.name
                subtitle: [Store.sourceLabel(modelData.source), modelData.installed ? i18n("Installed group") : i18n("Available group"), modelData.description].filter(Boolean).join(" · ")
                iconName: modelData.installed ? "folder-open" : "folder"
                clickable: true
                onClicked: Nav.push("GroupPage", {source: modelData.source, id: modelData.id, meta: modelData.meta, title: modelData.name})
            }
        }
    }
    LoadingState {
        visible: root.waiting > 0 && root.groups.length === 0
        text: i18n("Loading groups…")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: root.shown.length === 0 && !(root.waiting > 0 && root.groups.length === 0)
        iconName: "edit-none"
        text: root.groups.length === 0 ? i18n("This source has no package groups.") : i18n("No matches")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
