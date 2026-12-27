import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    readonly property var apps: Array.from(details.value ?? [])
    readonly property int overrides: apps.filter(app => app.hasOverride).length

    title: i18nc("@title", "Flatpak")
    iconName: "flatpak-discover"
    subtitle: !details.loaded ? "" : [
        i18np("%1 installed", "%1 installed", apps.filter(app => app.installed).length),
        i18n("%1 of app data", Store.formatBytes(apps.reduce((total, app) => total + app.bytes, 0))),
        overrides > 0 ? i18np("%1 with custom permissions", "%1 with custom permissions", overrides) : ""
    ].filter(Boolean).join(" · ")
    loading: details.loading && !details.loaded

    function reload() { details.load("flatpak_data"); }
    Component.onCompleted: reload()
    Connections {
        target: Store
        function onPackagesChanged() { root.reload(); }
    }
    Request { id: details }
    Request {
        id: clear
        onDone: {
            Store.toast(i18n("Application data removed."));
            root.reload();
        }
        onFailed: error => Store.toast(error)
    }
    actions: ToolbarButton {
        text: i18nc("@action:button", "Reload")
        icon.name: "view-refresh"
        onClicked: root.reload()
    }
    Kirigami.InlineMessage {
        visible: details.error !== ""
        type: Kirigami.MessageType.Error
        text: details.error
        Layout.fillWidth: true
    }
    Section {
        title: i18n("Installed applications")
        Repeater {
            model: root.apps.filter(app => app.installed)
            SectionRow {
                required property var modelData
                title: modelData.title
                subtitle: [modelData.name !== modelData.title ? modelData.name : "", i18n("%1 of data", modelData.size), modelData.hasOverride ? i18n("Custom permissions") : ""].filter(Boolean).join(" · ")
                iconSource: modelData.icon
                iconName: modelData.name
                iconSize: Kirigami.Units.iconSizes.medium
                clickable: true
                onClicked: Nav.push("FlatpakAppPage", {app: modelData.name, title: modelData.title, icon: modelData.icon})
            }
        }
        SectionRow {
            visible: !root.apps.some(app => app.installed)
            title: i18n("No Flatpak applications installed")
            subtitle: i18n("Install apps from Discover or Search.")
        }
    }
    Section {
        title: i18n("Leftovers from removed applications")
        description: i18n("Files and permissions that stayed behind when an application was removed.")
        Repeater {
            model: root.apps.filter(app => !app.installed)
            SectionRow {
                id: leftover
                required property var modelData
                title: modelData.title
                subtitle: [modelData.path, modelData.size, modelData.hasOverride ? i18n("Custom permissions") : ""].filter(Boolean).join(" · ")
                iconSource: modelData.icon
                iconName: modelData.name
                QQC2.Button {
                    visible: leftover.modelData.hasData
                    text: i18nc("@action:button", "Open Folder")
                    onClicked: Store.openFolder(leftover.modelData.path)
                }
                QQC2.Button {
                    text: i18nc("@action:button", "Remove…")
                    icon.name: "edit-delete"
                    enabled: !clear.loading
                    onClicked: Nav.preview(i18n("Remove leftovers of %1?", leftover.modelData.title),
                        i18n("Permanently removes this app's saved files and settings, and resets its permission overrides.") + "\n\n" + leftover.modelData.path + "  (" + leftover.modelData.size + ")",
                        i18nc("@action:button", "Delete"), () => clear.load("flatpak_clear", {app: leftover.modelData.name, leftovers: true}))
                }
            }
        }
        SectionRow {
            visible: details.loaded && !root.apps.some(app => !app.installed)
            title: i18n("No leftovers found")
            subtitle: i18n("Removed apps left nothing behind.")
        }
    }
}
