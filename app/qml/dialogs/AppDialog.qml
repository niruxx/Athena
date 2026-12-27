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
    padding: Kirigami.Units.largeSpacing
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Kirigami.Units.shortDuration; easing.type: Easing.InCubic }
        NumberAnimation { property: "scale"; from: 1; to: 0.97; duration: Kirigami.Units.shortDuration; easing.type: Easing.InCubic }
    }
    closePolicy: QQC2.Popup.CloseOnEscape
    // One that opens while another closes would leave the keyboard behind.
    onOpened: forceActiveFocus()

    footer: DialogButtons {
        visible: root.closeButton
        QQC2.Button {
            text: i18nc("@action:button", "Close")
            icon.name: "dialog-close"
            onClicked: root.close()
        }
    }
}
