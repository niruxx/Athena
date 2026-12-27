import QtQuick
import io.github.niruxx.athena

ScrollPage {
    title: i18nc("@title", "Tools")
    iconName: "configure"

    Section {
        title: i18n("Storage and recovery")
        SectionRow {
            title: i18n("Free Up Space")
            subtitle: i18n("Inspect package caches, unused dependencies and your files.")
            iconName: "edit-clear-all"
            clickable: true
            onClicked: Nav.push("CleanupPage")
        }
        SectionRow {
            title: i18n("Backup & Restore")
            subtitle: i18n("Copy configuration and Flatpak app data, with a portable app list.")
            iconName: "folder-sync"
            clickable: true
            onClicked: Nav.push("BackupPage")
        }
        SectionRow {
            title: i18n("Export & Import")
            subtitle: i18n("One JSON package list across your enabled sources.")
            iconName: "document-export"
            clickable: true
            onClicked: Nav.push("TransferPage")
        }
        SectionRow {
            title: i18n("Snapshots")
            subtitle: i18n("Manage configured Snapper or Timeshift snapshots.")
            iconName: "camera-photo"
            clickable: true
            onClicked: Nav.push("SnapshotsPage")
        }
    }
}
