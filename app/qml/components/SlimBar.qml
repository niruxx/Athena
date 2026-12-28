import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A scroll bar that stays quiet until it's used.
QQC2.ScrollBar {
    id: root

    padding: 2
    minimumSize: 0.06
    implicitWidth: Kirigami.Units.largeSpacing * 1.25
    implicitHeight: implicitWidth
    background: null
    contentItem: Rectangle {
        radius: Math.min(width, height) / 2
        color: Kirigami.Theme.textColor
        opacity: root.pressed ? 0.5 : root.hovered ? 0.36 : root.active ? 0.26 : 0.16
        Behavior on opacity { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
    }
}
