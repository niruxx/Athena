import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    id: root

    property string name

    wide: 40
    tall: 32
    title: i18nc("@title:window", "Other Versions of %1", name)
    closeButton: true
    Component.onCompleted: cached.load("versions", {name: name, archive: false})

    Request { id: cached }
    Request { id: archive }
    component Versions: Repeater {
        SectionRow {
            id: row
            required property var modelData
            title: modelData.version
            subtitle: i18nc("architecture · file", "%1 · %2", modelData.architecture, modelData.location)
            QQC2.Button {
                text: i18nc("@action:button", "Install…")
                Accessible.name: i18nc("@action:button", "Install version %1", row.modelData.version)
                enabled: !Transactions.running
                onClicked: {
                    root.close();
                    Transactions.runPlan(row.modelData, i18n("Install %1 %2?", root.name, row.modelData.version),
                        i18n("Pacman resolves this package's dependencies. An older version may be incompatible with the rest of the system."));
                }
            }
        }
    }

    contentItem: QQC2.ScrollView {
        id: scroll
        contentWidth: availableWidth
        ColumnLayout {
            width: scroll.availableWidth
            spacing: Kirigami.Units.gridUnit
            Section {
                title: i18n("Package cache")
                description: i18n("Installing an older version can require matching older dependencies.")
                Versions { model: cached.value ?? [] }
                SectionRow {
                    visible: !cached.value || cached.value.length === 0
                    title: cached.loading ? i18n("Loading…") : cached.error || i18n("No cached versions found.")
                }
            }
            Section {
                title: i18n("Arch Linux Archive")
                actions: QQC2.Button {
                    text: archive.loading ? i18n("Loading archive…") : i18nc("@action:button", "Load Archive Versions")
                    enabled: !archive.loading
                    onClicked: archive.load("versions", {name: root.name, archive: true})
                }
                Versions { model: archive.value ?? [] }
                SectionRow {
                    visible: archive.loaded && (!archive.value || archive.value.length === 0)
                    title: archive.error || i18n("No archive versions found. Check your connection.")
                }
            }
        }
    }
}
