import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A list to choose from.
QQC2.ComboBox {
    id: root

    // As wide as its widest choice.
    readonly property real widest: {
        let width = Kirigami.Units.gridUnit * 4;
        for (let i = 0; i < count; ++i) {
            width = Math.max(width, metrics.advanceWidth(textAt(i)));
        }
        return Math.min(Math.ceil(width) + 2, Kirigami.Units.gridUnit * 18);
    }
    FontMetrics { id: metrics; font: root.font }

    leftPadding: mirrored ? arrow.width + Kirigami.Units.largeSpacing * 2 : Kirigami.Units.largeSpacing * 1.5
    rightPadding: mirrored ? Kirigami.Units.largeSpacing * 1.5 : arrow.width + Kirigami.Units.largeSpacing * 2
    implicitWidth: widest + leftPadding + rightPadding
    implicitHeight: Style.control
    opacity: enabled ? 1 : 0.5

    contentItem: QQC2.Label {
        // The desktop style expects a text field, and asks where its cursor is.
        function positionToRectangle(position: int): rect { return Qt.rect(0, 0, 0, 0); }

        text: root.displayText
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        Accessible.ignored: true
    }
    indicator: Kirigami.Icon {
        id: arrow
        implicitWidth: Kirigami.Units.iconSizes.small
        implicitHeight: Kirigami.Units.iconSizes.small
        x: root.mirrored ? Kirigami.Units.largeSpacing : root.width - width - Kirigami.Units.largeSpacing
        y: (root.height - height) / 2
        source: "arrow-down-symbolic"
        rotation: root.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
    }
    background: Rectangle {
        radius: Style.radius
        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, root.down ? 0.16 : root.hovered ? 0.09 : 0)
        border.width: 1
        border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.18)
        Behavior on color { ColorFade {} }
        FocusRing { shown: root.visualFocus }
    }
    delegate: MenuEntry {
        required property int index
        width: ListView.view ? ListView.view.width : implicitWidth
        // Asked again when the choices change.
        text: root.count > 0 ? root.textAt(index) : ""
        highlighted: root.highlightedIndex === index
        font.weight: root.currentIndex === index ? Font.DemiBold : Font.Normal
    }
    popup: QQC2.Popup {
        y: root.height + Kirigami.Units.smallSpacing
        width: Math.max(root.width, Kirigami.Units.gridUnit * 8)
        height: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, Kirigami.Units.gridUnit * 20)
        margins: Kirigami.Units.largeSpacing
        padding: Kirigami.Units.smallSpacing
        transformOrigin: QQC2.Popup.Top
        background: PopupFrame {}
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: SlimBar {}
        }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.fast; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Style.normal; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Style.fast; easing.type: Easing.OutCubic }
        }
    }
}
