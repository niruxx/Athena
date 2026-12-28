import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A titled row of applications: side by side, or as a list.
ColumnLayout {
    id: root

    property string title
    property var apps: []
    // Shown after `apps` in a list, where there's room.
    property var more: []
    property bool grid: true
    property bool dates: false
    signal viewAll()

    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        Layout.fillWidth: true
        Kirigami.Heading {
            text: root.title
            level: 4
            font.weight: Font.DemiBold
            Layout.fillWidth: true
        }
        FlatButton {
            text: i18nc("@action:button", "View all")
            icon.name: "go-next"
            LayoutMirroring.enabled: true
            Accessible.name: i18nc("@action:button accessible", "View all: %1", root.title)
            onClicked: root.viewAll()
        }
    }
    Pane {
        visible: root.grid
        implicitHeight: tiles.implicitHeight + Kirigami.Units.smallSpacing * 2
        Layout.fillWidth: true
        RowLayout {
            id: tiles
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: 0
            uniformCellSizes: true
            Repeater {
                model: root.grid ? root.apps : []
                AppTile {
                    required property var modelData
                    required property int index
                    app: modelData
                    framed: false
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        visible: parent.index > 0
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: Kirigami.Units.largeSpacing; bottomMargin: Kirigami.Units.largeSpacing }
                        width: 1
                        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.1)
                    }
                }
            }
        }
    }
    Pane {
        visible: !root.grid
        implicitHeight: rows.implicitHeight + 2
        Layout.fillWidth: true
        ColumnLayout {
            id: rows
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0
            Repeater {
                model: root.grid ? [] : Array.from(root.apps).concat(Array.from(root.more))
                AppRow {
                    required property var modelData
                    app: modelData
                    showDate: root.dates
                    Layout.fillWidth: true
                }
            }
        }
    }
}
