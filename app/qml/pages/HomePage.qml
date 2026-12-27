import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    property int source: -1
    readonly property bool wide: width > Kirigami.Units.gridUnit * 44
    // Catalog rows for a list of application IDs, skipping missing ones.
    function pick(ids: var, count: int): var {
        const apps = [];
        for (const id of ids) {
            const row = Store.catalog.find(id);
            if (row >= 0) {
                const app = Store.catalog.get(row);
                if (root.source < 0 || Array.from(app.offers).some(offer => offer.source === root.source)) {
                    apps.push(app);
                }
            }
            if (apps.length === count) {
                break;
            }
        }
        return apps;
    }
    // Asks again when the catalog or the install state changes. The value has
    // to be used: compiled bindings drop reads that aren't.
    property int revision: 0
    readonly property var picks: revision >= 0 ? pick(Collections.suggested, 8) : []
    readonly property var featured: {
        // Another one every day, the same all day.
        const day = Math.floor(Date.now() / 86400000);
        const ids = Collections.featured;
        return revision >= 0 ? pick(ids.slice(day % ids.length).concat(ids.slice(0, day % ids.length)), 1)[0] ?? null : null;
    }

    title: i18n("Software Home")
    iconName: "go-home"

    function find() { search.forceActiveFocus(); }
    function reload() {
        Store.reload();
        dashboard.load();
    }
    Connections {
        target: Store.catalog
        function onDataChanged() { root.revision++; }
        function onCountChanged() { root.revision++; }
    }

    RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        Kirigami.SearchField {
            id: search
            placeholderText: i18n("Search applications and packages…")
            autoAccept: false
            focusSequence: ""
            onAccepted: if (text.trim() !== "") {
                Store.search(text, "name", root.source);
                Nav.open("search");
                text = "";
            }
            Layout.fillWidth: true
        }
        SourceCombo {
            source: root.source
            onChosen: source => root.source = source
        }
        ToolbarButton {
            text: i18nc("@action:button", "Reload")
            icon.name: "view-refresh"
            onClicked: root.reload()
        }
        ToolbarButton {
            text: Settings.gridView ? i18nc("@action:button", "Show as list") : i18nc("@action:button", "Show as grid")
            icon.name: Settings.gridView ? "view-list-details" : "view-grid"
            onClicked: Settings.gridView = !Settings.gridView
        }
    }

    QQC2.ScrollView {
        id: scroll
        contentWidth: availableWidth
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing * 1.5

            FeaturedApp {
                visible: root.featured !== null
                app: root.featured
                Layout.fillWidth: true
            }
            Pane {
                visible: Store.catalogLoading && Store.catalog.count === 0
                implicitHeight: Kirigami.Units.gridUnit * 13
                Layout.fillWidth: true
                LoadingState { anchors.fill: parent; text: i18n("Loading the application catalog…") }
            }
            Pane {
                visible: !Store.catalogLoading && Store.catalog.count === 0
                implicitHeight: Kirigami.Units.gridUnit * 13
                Layout.fillWidth: true
                NoCatalog { anchors.fill: parent }
            }

            GridLayout {
                visible: Store.catalog.count > 0
                columns: root.wide ? 6 : 3
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.largeSpacing
                uniformCellWidths: true
                Layout.fillWidth: true
                Repeater {
                    model: Collections.categories.slice(0, 6)
                    AccentButton {
                        required property var modelData
                        filled: false
                        implicitHeight: Kirigami.Units.gridUnit * 2.4
                        text: modelData.label
                        icon.name: modelData.icon
                        onClicked: {
                            Collections.category = modelData.key;
                            Nav.open("discover");
                        }
                        Layout.fillWidth: true
                    }
                }
            }

            AppCollection {
                visible: root.picks.length > 0
                title: i18n("Suggested applications")
                apps: root.picks.slice(0, root.wide ? 4 : 2)
                more: root.picks.slice(4)
                grid: Settings.gridView
                onViewAll: Nav.push("CollectionPage", {title: title, subtitle: i18n("A fixed list of well-known applications in your catalog"), ids: Collections.suggested})
                Layout.fillWidth: true
            }
            AppCollection {
                id: recent
                visible: recentFilter.count > 0
                title: i18n("Recently updated")
                apps: root.revision >= 0 ? Array.from({length: recentFilter.count}, (_, i) => recentFilter.get(i)) : []
                grid: false
                dates: true
                onViewAll: Nav.push("CollectionPage", {title: title, subtitle: i18n("Newest releases, by the dates developers publish"), sortKey: "released"})
                Layout.fillWidth: true
            }
            RecordFilter {
                id: recentFilter
                sourceModel: Store.catalog
                source: root.source
                sortKey: "released"
                descending: true
                limit: 4
            }
            Dashboard {
                id: dashboard
                Layout.fillWidth: true
            }
        }
    }
}
