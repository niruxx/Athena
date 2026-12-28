import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.CheckBox {
    id: root

    indicator: Item {
        // With the gap before the text.
        implicitWidth: box.width + (root.text !== "" ? Kirigami.Units.largeSpacing : 0)
        implicitHeight: box.height
        x: root.text === "" ? root.leftPadding + (root.availableWidth - width) / 2 : root.mirrored ? root.width - width - root.rightPadding : root.leftPadding
        y: root.topPadding + Math.round((root.availableHeight - height) / 2)
        opacity: root.enabled ? 1 : 0.45
        Rectangle {
            id: box
            width: Math.round(Kirigami.Units.gridUnit)
            height: width
            x: root.mirrored ? parent.width - width : 0
            radius: 5
            color: root.checked ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, root.hovered ? 0.1 : 0)
            border.width: root.checked ? 0 : 1.5
            border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.45)
            Behavior on color { ColorFade {} }
            Kirigami.Icon {
                anchors.centerIn: parent
                width: parent.width * 0.8
                height: width
                source: "checkmark"
                isMask: true
                color: Kirigami.Theme.highlightedTextColor
                scale: root.checked ? 1 : 0.4
                opacity: root.checked ? 1 : 0
                Behavior on scale { NumberAnimation { duration: Style.fast; easing.type: Easing.OutBack } }
                Behavior on opacity { NumberAnimation { duration: Style.fast } }
            }
            FocusRing { shown: root.visualFocus }
        }
    }
}
