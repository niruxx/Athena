import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Behind a row of a list: a rounded highlight, inside the frame's corners.
Item {
    property bool separated: false
    property alias fill: face.color

    Rectangle {
        visible: parent.separated
        x: Kirigami.Units.largeSpacing * 1.5
        width: parent.width - x * 2
        height: 1
        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.1)
    }
    Rectangle {
        id: face
        anchors.fill: parent
        anchors.leftMargin: Kirigami.Units.smallSpacing
        anchors.rightMargin: Kirigami.Units.smallSpacing
        anchors.topMargin: 3
        anchors.bottomMargin: 2
        radius: Style.radiusSmall
        color: "transparent"
        Behavior on color { ColorFade {} }
    }
}
