import QtCore
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    property var excluded: ({})
    readonly property var paths: Array.from(candidates.value ?? []).filter(path => chosen(path))
    // Configuration is preselected.
    function chosen(path: string): bool { return excluded[path] ?? path === ".config"; }

    title: i18nc("@title", "Backup & Restore")
    iconName: "folder-sync"
    Component.onCompleted: candidates.load("backup_candidates")

    Request { id: candidates }
    Request {
        id: create
        onDone: result => Store.toast(i18np("Backup saved. %1 link or special file skipped.", "Backup saved. %1 links or special files skipped.", result.skipped))
        onFailed: error => Store.toast(error)
    }
    Request {
        id: preview
        onDone: answer => {
            const plan = answer.preview;
            Nav.preview(i18n("Restore these files?"), [
                i18n("%1 files · %2 to replace", plan.files.length, plan.replaced), "", Array.from(plan.files).join("\n"), "",
                i18np("%1 package choice is included.", "%1 package choices are included.", plan.packages),
                plan.skipped.length > 0 ? i18n("Skipped when backed up: %1", Array.from(plan.skipped).join(", ")) : ""
            ].join("\n"), i18nc("@action:button", "Restore"), () => restore.load("backup_restore", {token: answer.token}));
        }
        onFailed: error => Store.toast(error)
    }
    Request {
        id: restore
        onDone: count => Store.toast(i18np("Restored %1 file.", "Restored %1 files.", count))
        onFailed: error => Store.toast(error)
    }
    Request {
        id: packages
        onDone: missing => Nav.push("MissingPackagesPage", {packages: missing})
        onFailed: error => Store.toast(error)
    }
    FileDialog {
        id: saveFile
        title: i18nc("@title:window", "Save Compressed Backup")
        fileMode: FileDialog.SaveFile
        currentFile: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/athena-backup.tar.gz"
        nameFilters: [i18n("Compressed backups (*.tar.gz)")]
        onAccepted: create.load("backup_create", {paths: root.paths, destination: Store.localPath(selectedFile), compressed: true})
    }
    FolderDialog {
        id: saveFolder
        title: i18nc("@title:window", "Choose Where to Put the Backup Folder")
        onAccepted: create.load("backup_create", {paths: root.paths, destination: Store.localPath(selectedFolder), compressed: false})
    }
    // Opening: a file or a folder, to restore files or to install apps.
    property bool appsOnly: false
    function read(url: url) {
        (appsOnly ? packages : preview).load(appsOnly ? "backup_packages" : "backup_preview", {path: Store.localPath(url)});
    }
    FileDialog {
        id: openFile
        title: i18nc("@title:window", "Open Compressed Backup")
        nameFilters: [i18n("Compressed backups (*.tar.gz)"), i18n("All files (*)")]
        onAccepted: root.read(selectedFile)
    }
    FolderDialog {
        id: openFolder
        title: i18nc("@title:window", "Open Backup Folder")
        onAccepted: root.read(selectedFolder)
    }

    Section {
        title: i18n("Create a backup")
        description: i18n("Choose configuration folders and Flatpak app data. Close apps first for a consistent copy. Links and special files are skipped and reported; backups may contain secrets, so store them securely. The app list of your enabled sources is included.")
        Repeater {
            model: candidates.value ?? []
            SwitchRow {
                required property string modelData
                title: modelData
                active: root.chosen(modelData)
                onRequested: active => root.excluded = Object.assign({}, root.excluded, {[modelData]: active})
            }
        }
        SectionRow { visible: !candidates.loaded || candidates.error !== ""; title: candidates.error || i18n("Looking for folders…") }
    }
    Section {
        title: i18n("Save selected files")
        description: i18n("Backups never overwrite an existing path. Plain copies are saved in a new timestamped folder; compressed copies use .tar.gz.")
        SectionRow {
            title: create.loading ? i18n("Saving…") : i18np("%1 folder selected", "%1 folders selected", root.paths.length)
            iconName: "document-save"
            QQC2.Button { text: i18nc("@action:button", "Compressed Backup…"); enabled: root.paths.length > 0 && !create.loading; onClicked: saveFile.open() }
            QQC2.Button { text: i18nc("@action:button", "Plain Folder Copy…"); enabled: root.paths.length > 0 && !create.loading; onClicked: saveFolder.open() }
        }
    }
    Section {
        title: i18n("Restore a backup")
        description: i18n("All paths and replacements are shown first. Close affected applications before restoring.")
        SectionRow {
            title: i18n("Files")
            subtitle: i18n("Restore files into your home directory. This doesn't install packages.")
            iconName: "document-revert"
            QQC2.Button { text: i18nc("@action:button", "From Compressed Backup…"); enabled: !preview.loading && !restore.loading; onClicked: { root.appsOnly = false; openFile.open(); } }
            QQC2.Button { text: i18nc("@action:button", "From Folder…"); enabled: !preview.loading && !restore.loading; onClicked: { root.appsOnly = false; openFolder.open(); } }
        }
        SectionRow {
            title: i18n("Apps")
            subtitle: i18n("Choose missing apps to install without restoring files.")
            iconName: "download"
            QQC2.Button { text: i18nc("@action:button", "From Compressed Backup…"); enabled: !packages.loading; onClicked: { root.appsOnly = true; openFile.open(); } }
            QQC2.Button { text: i18nc("@action:button", "From Folder…"); enabled: !packages.loading; onClicked: { root.appsOnly = true; openFolder.open(); } }
        }
    }
}
