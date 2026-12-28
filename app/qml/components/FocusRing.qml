import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Around a control that has the keyboard's attention.
Rectangle {
    property real inset: -3
    property bool shown: false

    anchors.fill: parent
    anchors.margins: inset
    radius: Style.radius - inset
    color: "transparent"
    border.width: 2
    border.color: Kirigami.Theme.focusColor
    visible: shown
}
