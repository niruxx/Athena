import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A dialog of a preferred size that shrinks with the window.
QQC2.Dialog {
    id: root

    property real wide: 32
    property real tall: 0
    // Only a Close button, for dialogs that ask nothing.
    property bool closeButton: false

    parent: QQC2.Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(Kirigami.Units.gridUnit * wide, (parent?.width ?? 0) - Kirigami.Units.gridUnit * 2)
    height: Math.min(tall > 0 ? Kirigami.Units.gridUnit * tall : implicitHeight, (parent?.height ?? 0) - Kirigami.Units.gridUnit * 2)
    modal: true
    focus: true
    padding: Kirigami.Units.largeSpacing * 1.5
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.normal; easing.type: Easing.OutCubic }
        NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: Style.slow; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Style.fast; easing.type: Easing.InCubic }
        NumberAnimation { property: "scale"; from: 1; to: 0.97; duration: Style.fast; easing.type: Easing.InCubic }
    }
    closePolicy: QQC2.Popup.CloseOnEscape

    QQC2.Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.5)
        radius: Style.windowRadius
        Behavior on opacity { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
    }
    background: Kirigami.ShadowedRectangle {
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        color: Kirigami.Theme.backgroundColor
        radius: Style.radiusLarge
        border.width: 1
        border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.18)
        shadow.size: Kirigami.Units.gridUnit * 1.5
        shadow.yOffset: 4
        shadow.color: Qt.rgba(0, 0, 0, 0.35)
    }
    header: Kirigami.Heading {
        visible: root.title !== ""
        text: root.title
        textFormat: Text.PlainText
        level: 2
        font.weight: Font.Bold
        elide: Text.ElideRight
        leftPadding: Kirigami.Units.largeSpacing * 2
        rightPadding: leftPadding
        topPadding: Kirigami.Units.largeSpacing * 1.75
        bottomPadding: Kirigami.Units.smallSpacing
    }
    // One that opens while another closes would leave the keyboard behind.
    onOpened: forceActiveFocus()
    onVisibleChanged: Nav.dialogs += visible ? 1 : -1

    footer: DialogButtons {
        visible: root.closeButton
        PushButton {
            text: i18nc("@action:button", "Close")
            icon.name: "dialog-close"
            onClicked: root.close()
        }
    }
}
