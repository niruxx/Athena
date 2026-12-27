import QtCore
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import io.github.niruxx.athena

ScrollPage {
    id: root

    title: i18nc("@title", "Export & Import")
    iconName: "document-export"

    FileDialog {
        id: exportFile
        title: i18nc("@title:window", "Export Package List")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        currentFile: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/athena-packages.json"
        nameFilters: [i18n("Package lists (*.json)")]
        onAccepted: save.load("export", {path: Store.localPath(selectedFile)})
    }
    FileDialog {
        id: importFile
        title: i18nc("@title:window", "Import Package List")
        nameFilters: [i18n("Package lists (*.json)"), i18n("All files (*)")]
        onAccepted: open.load("import", {path: Store.localPath(selectedFile)})
    }
    Request {
        id: save
        onDone: Store.toast(i18n("Package list exported."))
        onFailed: error => Store.toast(error)
    }
    Request {
        id: open
        onDone: missing => Nav.push("MissingPackagesPage", {packages: missing})
        onFailed: error => Store.toast(error)
    }
    Section {
        title: i18n("Portable package list")
        description: i18n("Native packages explicitly installed, Flatpak apps with their remote and installation scope, and Snap apps. Enable every source you want included before exporting. Package versions and repositories must still be available on the destination system.")
        SectionRow {
            title: i18n("Export installed choices")
            subtitle: i18n("Writes a versioned JSON file. Dependencies will be resolved during import.")
            iconName: "document-export"
            QQC2.Button { text: save.loading ? i18n("Exporting…") : i18nc("@action:button", "Export…"); enabled: !save.loading; onClicked: exportFile.open() }
        }
        SectionRow {
            title: i18n("Import package list")
            subtitle: i18n("Shows missing packages to select. AUR packages always require source review.")
            iconName: "document-import"
            QQC2.Button { text: open.loading ? i18n("Reading…") : i18nc("@action:button", "Import…"); enabled: !open.loading; onClicked: importFile.open() }
        }
    }
}
