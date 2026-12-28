import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Athena's button. kind: normal, primary (filled with the accent color), flat.
QQC2.Button {
    id: root

    property string kind: flat ? "flat" : "normal"
    readonly property color foreground: kind === "primary" ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
    readonly property bool labelled: text !== "" && display !== QQC2.AbstractButton.IconOnly

    Kirigami.Theme.inherit: kind === "flat"
    leftPadding: labelled ? Kirigami.Units.largeSpacing * 1.5 : Kirigami.Units.smallSpacing * 1.5
    rightPadding: leftPadding
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: topPadding
    implicitHeight: Math.max(Style.control, implicitContentHeight + topPadding + bottomPadding)
    implicitWidth: Math.max(implicitHeight, implicitContentWidth + leftPadding + rightPadding)
    opacity: enabled ? 1 : 0.45
    scale: down ? 0.97 : 1
    Behavior on opacity { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
    Keys.onReturnPressed: click()

    background: Rectangle {
        // The desktop style asks its own background to redraw.
        function updateItem() {}

        radius: Style.radius
        color: {
            const text = Kirigami.Theme.textColor;
            if (root.kind === "primary") {
                const accent = Kirigami.Theme.highlightColor;
                return root.down ? Qt.darker(accent, 1.15) : root.hovered ? Qt.lighter(accent, 1.07) : accent;
            }
            if (root.checked) {
                return Qt.alpha(Kirigami.Theme.highlightColor, root.hovered ? 0.34 : 0.26);
            }
            if (root.kind === "flat") {
                return Qt.alpha(text, root.down ? 0.16 : root.hovered ? 0.09 : 0);
            }
            return Style.mix(Kirigami.Theme.backgroundColor, text, root.down ? 0.16 : root.hovered ? 0.09 : 0);
        }
        border.width: root.kind === "normal" ? 1 : 0
        border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.18)
        Behavior on color { ColorFade {} }
        FocusRing { shown: root.visualFocus }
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
                visible: root.icon.name !== "" && root.display !== QQC2.AbstractButton.TextOnly
                source: root.icon.name
                isMask: root.kind === "primary"
                color: root.foreground
                implicitWidth: root.labelled ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium * 0.9
                implicitHeight: implicitWidth
            }
            QQC2.Label {
                visible: root.labelled
                text: root.Kirigami.MnemonicData.richTextLabel
                color: root.foreground
                font.weight: root.kind === "primary" ? Font.DemiBold : Font.Medium
                elide: Text.ElideRight
                Accessible.ignored: true
                Layout.fillWidth: true
            }
        }
    }
}
