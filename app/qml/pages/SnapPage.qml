import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    title: i18nc("@title", "Snap")
    iconName: "snap-store"
    subtitle: i18np("%1 installed", "%1 installed", snaps.count)
    loading: Store.installedLoading && snaps.count === 0

    RecordFilter {
        id: snaps
        sourceModel: Store.installed
        source: Store.sourceIndex("snap")
        sortKey: "title"
    }
    actions: ToolbarButton {
        text: i18nc("@action:button", "Reload")
        icon.name: "view-refresh"
        onClicked: root.reload()
    }
    Section {
        title: i18n("Installed snaps")
        description: i18n("Choose a snap to switch channels, revert, or manage interfaces.")
        Repeater {
            model: snaps
            SectionRow {
                required property var record
                title: record.title
                subtitle: [record.installedVersion ? i18n("Version %1", record.installedVersion) : "", record.repository, record.size].filter(Boolean).join(" · ")
                iconSource: record.icon
                iconName: record.name
                iconSize: Kirigami.Units.iconSizes.medium
                clickable: true
                onClicked: Nav.push("SnapAppPage", {name: record.name, title: record.title, icon: record.icon})
            }
        }
        SectionRow {
            visible: snaps.count === 0
            title: i18n("No snaps installed")
            subtitle: i18n("Install snaps from Search.")
        }
    }
}
