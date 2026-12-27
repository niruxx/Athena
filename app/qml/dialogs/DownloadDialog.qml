import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    id: root

    property var records: []
    property bool dependencies: false

    title: i18nc("@title:window", "Download Packages")
    contentItem: QQC2.Label {
        text: i18n("Include dependencies? Flatpak downloads into its own cache; other sources use the folder you choose.")
        wrapMode: Text.Wrap
    }
    FolderDialog {
        id: folder
        title: i18nc("@title:window", "Download to Folder")
        onAccepted: {
            Transactions.download(root.records, selectedFolder, root.dependencies);
            root.close();
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            text: i18nc("@action:button", "Packages Only…")
            onClicked: { root.dependencies = false; folder.open(); }
        }
        QQC2.Button {
            text: i18nc("@action:button", "Include Dependencies…")
            onClicked: { root.dependencies = true; folder.open(); }
        }
        QQC2.Button {
            text: i18nc("@action:button", "Cancel")
            icon.name: "dialog-cancel"
            onClicked: root.close()
        }
    }
}
