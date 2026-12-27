import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Everything a destructive tool is about to do. Shown even when ordinary
// confirmations are turned off.
AppDialog {
    id: root

    property string text
    property string verb
    property var action

    wide: 40
    tall: 30
    contentItem: ColumnLayout {
        QQC2.Label {
            text: i18n("Review the exact changes below before continuing.")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        TextPane {
            label: root.title
            text: root.text
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            text: root.verb
            icon.name: "data-warning"
            onClicked: root.accept()
        }
        QQC2.Button {
            text: i18nc("@action:button", "Cancel")
            icon.name: "dialog-cancel"
            focus: true
            onClicked: root.reject()
        }
    }
    onAccepted: action()
}
