import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.Switch {
    id: root

    indicator: Rectangle {
        implicitWidth: Math.round(implicitHeight * 1.75)
        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.25)
        x: root.leftPadding
        y: root.topPadding + Math.round((root.availableHeight - height) / 2)
        radius: height / 2
        opacity: root.enabled ? 1 : 0.45
        color: root.checked ? Kirigami.Theme.highlightColor : Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, root.hovered ? 0.2 : 0.14)
        border.width: root.checked ? 0 : 1
        border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.26)
        Behavior on color { ColorFade {} }
        Rectangle {
            readonly property bool atEnd: root.checked !== root.mirrored
            width: parent.height - 6
            height: width
            radius: width / 2
            y: 3
            x: atEnd ? parent.width - width - 3 : 3
            color: root.checked ? Kirigami.Theme.highlightedTextColor : Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.68)
            Behavior on x { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
        }
        FocusRing { shown: root.visualFocus; radius: height / 2 }
    }
}
