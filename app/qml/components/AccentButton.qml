import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The main action, filled with the accent color.
QQC2.Button {
    id: root

    // Without the fill, it's an ordinary button of the same size.
    property bool filled: true
    readonly property color foreground: filled ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

    implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.7, contentItem.implicitHeight + Kirigami.Units.smallSpacing * 2)
    implicitWidth: contentItem.implicitWidth + Kirigami.Units.largeSpacing * 2
    opacity: enabled ? 1 : 0.5
    scale: down ? 0.97 : 1
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
    Keys.onReturnPressed: click()

    background: Rectangle {
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Button
        radius: Style.radius
        color: {
            const base = root.filled ? Kirigami.Theme.highlightColor : Kirigami.Theme.backgroundColor;
            return root.down ? Qt.darker(base, 1.15) : root.hovered ? Kirigami.ColorUtils.tintWithAlpha(base, Kirigami.Theme.highlightedTextColor, 0.12) : base;
        }
        Behavior on color { ColorFade {} }
        border.width: root.visualFocus || !root.filled ? 1 : 0
        border.color: root.visualFocus ? (root.filled ? Kirigami.Theme.textColor : Kirigami.Theme.focusColor)
            : Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
    }
    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        RowLayout {
            id: row
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width)
            spacing: Kirigami.Units.smallSpacing * 1.5
            LayoutMirroring.enabled: root.LayoutMirroring.enabled
            Kirigami.Icon {
                visible: root.icon.name !== ""
                source: root.icon.name
                isMask: true
                color: root.foreground
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }
            QQC2.Label {
                text: root.text.replace(/&(?=\S)/, "")
                color: root.foreground
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }
}
