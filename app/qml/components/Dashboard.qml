import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The state of the system, on Home. Never asks for a password.
GridLayout {
    id: root

    function load() {
        cache.load("cache_total");
        snapshot.load("snapshot_summary");
        activity.load("timeline", {limit: 5});
    }
    function count(model: var, source: int): int {
        let total = 0;
        for (let row = 0; row < model.count; ++row) {
            total += model.data(model.index(row, 0), RecordModel.Source) === source ? 1 : 0;
        }
        return total;
    }

    columns: width > Kirigami.Units.gridUnit * 44 ? 2 : 1
    columnSpacing: Kirigami.Units.gridUnit
    rowSpacing: Kirigami.Units.gridUnit
    uniformCellWidths: true
    Component.onCompleted: load()

    Connections {
        target: Store
        function onPackagesChanged() { root.load(); }
    }
    Request { id: cache }
    Request { id: snapshot }
    Request { id: activity }

    Section {
        title: i18n("This system")
        Layout.alignment: Qt.AlignTop
        actions: QQC2.Button {
            text: i18nc("@action:button", "Update Everything…")
            icon.name: "system-software-update"
            enabled: Store.updates.count > 0 && !Transactions.running
            onClicked: Transactions.updateAll()
        }
        Repeater {
            model: Store.sources
            SectionRow {
                id: sourceRow
                required property var modelData
                readonly property int installed: Store.installed.count > 0 ? root.count(Store.installed, modelData.source) : 0
                readonly property int pending: Store.updates.count > 0 ? root.count(Store.updates, modelData.source) : 0
                title: modelData.label
                subtitle: Store.installedLoading && installed === 0 ? i18n("Checking…")
                    : i18nc("installed packages · updates", "%1 · %2", i18np("%1 installed", "%1 installed", installed),
                        modelData.key === "aur" ? i18np("%1 update waiting for review", "%1 updates waiting for review", pending) : i18np("%1 pending update", "%1 pending updates", pending))
                QQC2.Button {
                    visible: sourceRow.pending > 0
                    text: sourceRow.modelData.key === "aur" ? i18nc("@action:button", "Review…") : i18nc("@action:button", "Update…")
                    Accessible.name: i18nc("@action:button accessible: action, source", "%1 %2", text, sourceRow.modelData.label)
                    enabled: !Transactions.running
                    onClicked: Transactions.updateAll(sourceRow.modelData.source)
                }
            }
        }
        SectionRow {
            title: i18n("Package cache")
            subtitle: cache.loading ? i18n("Calculating…") : cache.error || (cache.value
                ? i18n("Up to %1", cache.value.size) + (cache.value.errors > 0 ? " · " + i18np("%1 unreadable path", "%1 unreadable paths", cache.value.errors) : "") : "")
            QQC2.Button {
                text: i18nc("@action:button", "Free Up Space…")
                onClicked: Nav.push("CleanupPage")
            }
        }
        SectionRow {
            title: i18n("Latest snapshot")
            subtitle: snapshot.loading ? i18n("Checking…") : snapshot.error || (snapshot.value ?? "")
            QQC2.Button {
                text: i18nc("@action:button", "Snapshots…")
                onClicked: Nav.push("SnapshotsPage")
            }
        }
    }
    ColumnLayout {
        spacing: Kirigami.Units.gridUnit
        Layout.alignment: Qt.AlignTop
        Section {
            title: i18n("Recent activity")
            actions: QQC2.ToolButton {
                text: i18nc("@action:button", "View all")
                onClicked: Nav.open("history")
            }
            Repeater {
                model: activity.value ?? []
                SectionRow {
                    required property var modelData
                    title: modelData.event
                    subtitle: i18nc("date · source", "%1 · %2", Store.formatDateTime(modelData.timestamp ?? 0) || modelData.date, modelData.source)
                }
            }
            SectionRow {
                visible: !activity.value || activity.value.length === 0
                title: activity.loading ? i18n("Checking…") : activity.error || i18n("No recent activity reported.")
            }
        }
        Section {
            visible: Store.news.length > 0
            title: Store.system.news?.name ?? ""
            actions: QQC2.ToolButton {
                text: i18nc("@action:button", "View all")
                onClicked: Nav.open("news")
            }
            Repeater {
                model: Array.from(Store.news).slice(0, 2)
                SectionRow {
                    required property var modelData
                    title: modelData.title
                    subtitle: modelData.date
                    clickable: true
                    onClicked: Nav.open("news")
                }
            }
        }
    }
}
