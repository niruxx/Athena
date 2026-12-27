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
    // Packages to list instead of the text.
    property var changes: []
    property string verb
    property var action

    wide: 40
    tall: changes.length > 0 ? 0 : 30
    contentItem: ColumnLayout {
        QQC2.Label {
            text: root.changes.length > 0 ? i18np("%1 package will be removed.", "%1 packages will be removed.", root.changes.length) : i18n("Review the exact changes below before continuing.")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        ChangeList {
            visible: root.changes.length > 0
            changes: root.changes
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        TextPane {
            visible: root.changes.length === 0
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
