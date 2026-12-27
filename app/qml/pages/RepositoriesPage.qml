import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    signal reloading()

    title: i18nc("@title", "Repositories")
    iconName: "folder-remote"
    subtitle: i18n("Where packages come from")
    function reload() { reloading(); }

    actions: [
        QQC2.Button {
            text: i18nc("@action:button", "Update Package Lists")
            icon.name: "view-refresh"
            enabled: !Transactions.running
            onClicked: Transactions.named({what: "refresh"}, i18n("Update package lists"), i18n("Downloads the current package lists from every source."))
        },
        ToolbarButton {
            text: i18nc("@action:button", "Reload")
            icon.name: "view-refresh"
            onClicked: root.reload()
        }
    ]
    Repeater {
        model: Store.sources
        Section {
            id: section
            required property var modelData
            // Snap: one store, nothing to configure.
            visible: list.loading || (list.value ?? []).length > 0 || modelData.canAddRepository || list.error !== ""
            title: modelData.name
            description: modelData.key === "flatpak" ? i18n("Remotes") : i18n("Repositories")

            function load() { list.load("repositories", {source: modelData.source}); }
            Component.onCompleted: load()
            Connections {
                target: root
                function onReloading() { section.load(); }
            }
            Request { id: list }
            Request {
                id: change
                // Either way, show what actually took effect.
                onDone: section.load()
                onFailed: error => {
                    Store.toast(i18n("Couldn't change the repository: %1", error));
                    section.load();
                }
            }
            actions: QQC2.Button {
                visible: section.modelData.canAddRepository
                text: i18nc("@action:button", "Add…")
                icon.name: "list-add"
                Accessible.name: i18nc("@action:button", "Add a %1 repository", section.modelData.label)
                onClicked: Nav.dialog("AddRepositoryDialog", {source: section.modelData.source, done: () => section.load()})
            }
            Repeater {
                model: list.value ?? []
                SwitchRow {
                    required property var modelData
                    title: modelData.name || modelData.id
                    subtitle: modelData.url
                    active: modelData.enabled
                    enabled: !change.loading && !list.loading
                    onRequested: active => change.load("repository_enable", {source: section.modelData.source, id: modelData.id, enabled: active})
                }
            }
            SectionRow {
                visible: (list.value ?? []).length === 0
                title: list.loading ? i18n("Loading repositories…") : list.error || i18n("None configured")
            }
        }
    }
}
