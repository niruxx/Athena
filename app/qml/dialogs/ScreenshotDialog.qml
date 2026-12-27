import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    id: root

    property var screenshots: []
    property int index: 0

    // As much of the window as there is.
    wide: 1000
    tall: 1000
    title: i18nc("@title:window", "Screenshot %1 of %2", index + 1, screenshots.length)
    closeButton: true

    contentItem: Item {
        focus: true
        Keys.onLeftPressed: root.index = Math.max(0, root.index - 1)
        Keys.onRightPressed: root.index = Math.min(root.screenshots.length - 1, root.index + 1)
        Image {
            id: image
            anchors.fill: parent
            anchors.leftMargin: Kirigami.Units.gridUnit * 2.5
            anchors.rightMargin: Kirigami.Units.gridUnit * 2.5
            source: "image://athena/screenshot/" + encodeURIComponent(root.screenshots[root.index])
            asynchronous: true
            fillMode: implicitWidth > width || implicitHeight > height ? Image.PreserveAspectFit : Image.Pad
        }
        QQC2.BusyIndicator { anchors.centerIn: parent; running: image.status === Image.Loading; visible: running }
        ToolbarButton {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: i18nc("@action:button", "Previous")
            icon.name: "go-previous"
            enabled: root.index > 0
            onClicked: root.index--
        }
        ToolbarButton {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: i18nc("@action:button", "Next")
            icon.name: "go-next"
            enabled: root.index < root.screenshots.length - 1
            onClicked: root.index++
        }
    }
}
