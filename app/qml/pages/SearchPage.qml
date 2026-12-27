import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    title: i18nc("@title", "Search")
    iconName: "search"
    subtitle: i18n("Every package from every source")
    status: Store.results.checkedCount > 0 ? i18np("%1 package selected", "%1 packages selected", Store.results.checkedCount)
        : Store.query === "" ? "" : Store.searching ? i18n("Searching for “%1”…", Store.query) : i18np("%1 result", "%1 results", results.count)

    function find() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function reload() { run(); }
    function run() { Store.search(search.text, mode.current, sources.source); }

    actions: QQC2.Button {
        text: i18nc("@action:button", "Package Groups")
        icon.name: "folder"
        visible: Array.from(Store.sources).some(source => source.native)
        onClicked: Nav.push("GroupsPage")
    }

    RecordFilter {
        id: results
        sourceModel: Store.results
        sortKey: "rank"
        state: installState.currentValue ?? ""
        repository: repository.text
        architecture: architecture.text
    }
    RecordFilter {
        id: suggestions
        sourceModel: search.text.length > 1 && search.text.trim() !== Store.query ? Store.catalog : null
        text: search.text
        limit: 6
    }
    Connections {
        target: Store
        // Also when Home or Discover started the search.
        function onQueryChanged() { search.text = Store.query; }
    }
    Component.onCompleted: search.text = Store.query

    RowLayout {
        Layout.fillWidth: true
        Kirigami.SearchField {
            id: search
            focus: true
            autoAccept: false
            focusSequence: ""
            placeholderText: i18n("Package name or description…")
            onAccepted: root.run()
            Keys.onDownPressed: table.forceActiveFocus()
            Layout.fillWidth: true
        }
        SourceCombo {
            id: sources
            onChosen: chosen => {
                source = chosen;
                root.run();
            }
        }
        QQC2.Button {
            text: i18nc("@action:button", "Search")
            icon.name: "search"
            enabled: search.text.trim() !== ""
            onClicked: root.run()
        }
    }
    Flow {
        visible: suggestions.count > 0
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true
        QQC2.Label {
            text: i18n("Applications:")
            color: Kirigami.Theme.disabledTextColor
            height: Kirigami.Units.gridUnit * 1.8
            verticalAlignment: Text.AlignVCenter
        }
        Repeater {
            model: suggestions
            QQC2.ToolButton {
                required property var record
                text: record.title
                onClicked: Nav.details(record)
            }
        }
    }
    RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        SegmentedControl {
            id: mode
            current: "name"
            options: [{key: "name", label: i18n("Name")}, {key: "provides", label: i18n("Provides")}, {key: "requires", label: i18n("Required by")}]
            onChosen: key => {
                current = key;
                root.run();
            }
        }
        QQC2.ComboBox {
            id: installState
            textRole: "label"
            valueRole: "key"
            Accessible.name: i18nc("@label", "Install state")
            model: [{key: "", label: i18n("Installed or not")}, {key: "installed", label: i18n("Installed")}, {key: "available", label: i18n("Not installed")}]
        }
        QQC2.TextField {
            id: repository
            placeholderText: i18n("Repository")
            Accessible.name: placeholderText
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.TextField {
            id: architecture
            placeholderText: i18n("Architecture")
            Accessible.name: placeholderText
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 10
        }
        Item { Layout.fillWidth: true }
        QQC2.BusyIndicator {
            visible: Store.searching
            running: visible
            implicitHeight: Kirigami.Units.iconSizes.smallMedium
            implicitWidth: implicitHeight
        }
    }
    SelectionBar { model: Store.results }
    PackageTable {
        id: table
        visible: results.count > 0
        filter: results
        columns: [
            {key: "title", title: i18nc("@title:column", "Package")},
            {key: "summary", title: i18nc("@title:column", "Description"), stretch: 3, minimum: 58},
            {key: "availableVersion", title: i18nc("@title:column", "Version"), width: 9, minimum: 34},
            {key: "installedVersion", title: i18nc("@title:column", "Installed"), width: 9, minimum: 44},
            {key: "source", title: i18nc("@title:column", "Source"), width: 5},
            {key: "repository", title: i18nc("@title:column", "Repository"), width: 7, minimum: 50}
        ].concat(Settings.showArchitecture ? [{key: "architecture", title: i18nc("@title:column", "Architecture"), width: 6, minimum: 40}] : [])
         .concat(Settings.showSize ? [{key: "size", title: i18nc("@title:column", "Size"), width: 6, minimum: 40}] : [])
        onActivated: record => Nav.details(record)
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    LoadingState {
        visible: results.count === 0 && Store.searching
        text: i18n("Searching…")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: results.count === 0 && !Store.searching
        iconName: "search"
        text: Store.query === "" ? i18n("Search every source at once") : i18n("Nothing found for “%1”", Store.query)
        explanation: Store.query === "" ? i18n("“Provides” finds the package that contains a command or library, and “Required by” finds what depends on a package.")
            : i18n("Check the spelling, the filters, and the source.")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
