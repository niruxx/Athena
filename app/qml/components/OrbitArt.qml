import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Orbits around the logo. The planets travel as you move through the pages.
Item {
    id: root

    property point center
    // What the orbits fade into at the bottom.
    property color ground: Kirigami.Theme.backgroundColor
    // The open page's place among the destinations, from 0 to 1.
    property real progress: 0
    Behavior on progress { NumberAnimation { duration: Style.slow * 2; easing.type: Easing.OutCubic } }

    clip: true

    Repeater {
        model: [{r: 28, a: 0.40}, {r: 58, a: 0.34}, {r: 96, a: 0.28}, {r: 140, a: 0.21}, {r: 188, a: 0.15}]
        Rectangle {
            required property var modelData
            x: root.center.x - modelData.r
            y: root.center.y - modelData.r
            width: modelData.r * 2
            height: width
            radius: modelData.r
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.focusColor, modelData.a)
        }
    }
    Repeater {
        model: [{r: 96, size: 7, from: -10, to: 10, fill: 0.85}, {r: 140, size: 5, from: 7, to: -7, fill: 0.55}]
        Item {
            id: orbit
            required property var modelData
            x: root.center.x
            y: root.center.y
            rotation: modelData.from + (modelData.to - modelData.from) * root.progress
            transformOrigin: Item.TopLeft
            Rectangle {
                x: orbit.modelData.r - width / 2 - 0.5
                y: -height / 2
                width: orbit.modelData.size
                height: width
                radius: width / 2
                color: Qt.alpha(Kirigami.Theme.focusColor, orbit.modelData.fill)
            }
        }
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: parent.height * 0.5
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.ground, 0) }
            GradientStop { position: 1; color: root.ground }
        }
    }
}
