import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A catalog filter's applications as a grid or a list. Only what's on screen
// exists, however long the catalog.
Item {
    id: root

    required property RecordFilter filter

    // Another category, or the other view.
    Connections {
        target: Collections
        function onCategoryChanged() { appear.restart(); }
    }
    Connections {
        target: Settings
        function onGridViewChanged() { appear.restart(); }
    }
    Appear { id: appear; target: root }

    GridView {
        id: grid
        readonly property int columns: Math.max(1, Math.floor(width / (Kirigami.Units.gridUnit * 16)))
        anchors.fill: parent
        visible: Settings.gridView
        model: visible ? root.filter : null
        cellWidth: Math.floor((width - Kirigami.Units.gridUnit * 0.8) / columns)
        cellHeight: Kirigami.Units.gridUnit * 6.4 + Kirigami.Units.largeSpacing
        clip: true
        reuseItems: true
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
        Kirigami.WheelHandler { target: grid }
        Keys.onReturnPressed: if (currentIndex >= 0) Nav.details(root.filter.get(currentIndex))
        delegate: Item {
            id: cell
            required property var record
            width: grid.cellWidth
            height: grid.cellHeight
            AppTile {
                app: cell.record
                highlighted: cell.GridView.isCurrentItem && grid.activeFocus
                anchors.fill: parent
                anchors.rightMargin: Kirigami.Units.largeSpacing
                anchors.bottomMargin: Kirigami.Units.largeSpacing
            }
        }
    }
    Pane {
        anchors.fill: parent
        visible: !Settings.gridView
        clip: true
        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 1
            model: Settings.gridView ? null : root.filter
            clip: true
            reuseItems: true
            activeFocusOnTab: true
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            Kirigami.WheelHandler { target: list }
            Keys.onReturnPressed: if (currentIndex >= 0) Nav.details(root.filter.get(currentIndex))
            delegate: AppRow {
                required property var record
                app: record
                highlighted: ListView.isCurrentItem && list.activeFocus
                width: ListView.view.width - Kirigami.Units.gridUnit * 0.8
            }
        }
    }
}
