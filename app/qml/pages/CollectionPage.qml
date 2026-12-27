import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// "View all" of a collection on Home: a list of IDs, or the catalog sorted.
AppPage {
    id: root

    property var ids: []
    property string sortKey

    iconName: "view-list-icons"
    status: i18np("%1 application", "%1 applications", root.ids.length > 0 ? some.count : all.count)

    RecordModel { id: chosen }
    RecordFilter { id: some; sourceModel: chosen }
    RecordFilter { id: all; sourceModel: root.ids.length > 0 ? null : Store.catalog; sortKey: root.sortKey; descending: true; limit: 200 }

    function fill() {
        chosen.fill(ids.map(id => Store.catalog.find(id)).filter(row => row >= 0).map(row => Store.catalog.get(row)));
    }
    Component.onCompleted: fill()
    Connections {
        target: Store.catalog
        enabled: root.ids.length > 0
        function onCountChanged() { root.fill(); }
        function onDataChanged() { root.fill(); }
    }

    AppBrowser {
        filter: root.ids.length > 0 ? some : all
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
