import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    readonly property string tool: provider.value ?? ""
    readonly property bool timeshift: tool.toLowerCase().includes("timeshift")
    readonly property var actionsFor: timeshift ? [
        {key: "restore", label: i18nc("@action:button", "Restore…"), text: i18n("Opens Timeshift. Select this snapshot there, then Restore to choose target disks and bootloader settings.")},
        {key: "delete", label: i18nc("@action:button", "Delete…"), text: i18n("Permanently deletes this snapshot.")}
    ] : [
        {key: "rollback", label: i18nc("@action:button", "Rollback…"), text: i18n("Creates a new default Btrfs subvolume from this snapshot. Restart to boot it. Requires a rollback-capable configuration.")},
        {key: "undo", label: i18nc("@action:button", "Undo Changes…"), text: i18n("Reverts ALL changes between this snapshot and the current filesystem, immediately. Save work and close applications first.")},
        {key: "delete", label: i18nc("@action:button", "Delete…"), text: i18n("Permanently deletes this snapshot.")}
    ]

    title: i18nc("@title", "Snapshots")
    iconName: "camera-photo"
    subtitle: tool
    loading: provider.loading
    function reload() { provider.load("snapshot_provider"); }
    Component.onCompleted: reload()

    Request { id: provider }
    Request { id: list }
    Request {
        id: prepare
        property var action
        property string snapshot
        // Shown even when confirmations are off: this can't be undone.
        onDone: plan => Nav.preview(i18nc("action, snapshot", "%1 %2", action.label.replace("…", ""), snapshot), action.text + "\n\n" + Array.from(plan.commands).join("\n"),
            i18nc("@action:button", "Continue"), () => Transactions.runPlan(plan, action.label.replace("…", ""), "", true, true))
        onFailed: error => Store.toast(error)
    }

    EmptyState {
        visible: provider.loaded && root.tool === ""
        iconName: "camera-photo"
        text: i18n("No snapshot provider found")
        explanation: i18n("Install and configure Snapper or Timeshift.")
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 16
    }
    Section {
        visible: root.tool !== ""
        title: i18n("System snapshots")
        description: i18n("Uses the configured root Snapper profile or Timeshift. Configure the tool before use. Snapshots cover only the filesystems included in that tool's configuration.")
        SectionRow {
            title: i18n("Take a snapshot")
            subtitle: i18n("Creates one snapshot with the description “Athena manual snapshot”.")
            iconName: "list-add"
            QQC2.Button {
                text: i18nc("@action:button", "Take…")
                enabled: !Transactions.running
                onClicked: Transactions.named({what: "snapshot", value: "create"}, i18n("Take a snapshot?"), i18n("Uses the snapshot tool's configured filesystems and destination."))
            }
        }
        SectionRow {
            title: i18n("List snapshots")
            subtitle: root.timeshift ? i18n("Authentication is requested only when you choose to list.") : i18n("Listing uses your configured Snapper permissions.")
            iconName: "view-list-details"
            QQC2.Button {
                text: list.loading ? i18n("Loading…") : root.timeshift ? i18nc("@action:button", "List as Administrator…") : i18nc("@action:button", "List")
                enabled: !list.loading
                onClicked: list.load("snapshot_list")
            }
        }
    }
    Kirigami.InlineMessage {
        visible: list.error !== ""
        type: Kirigami.MessageType.Error
        text: list.error
        Layout.fillWidth: true
    }
    Section {
        visible: list.loaded && list.error === ""
        title: i18np("%1 snapshot", "%1 snapshots", (list.value ?? []).length)
        Repeater {
            model: list.value ?? []
            SectionRow {
                id: row
                required property var modelData
                title: i18nc("number, date", "%1 · %2", modelData.id, modelData.date)
                subtitle: modelData.description
                Repeater {
                    model: root.actionsFor
                    QQC2.Button {
                        required property var modelData
                        text: modelData.label
                        QQC2.ToolTip.text: modelData.text
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                        enabled: !prepare.loading && !Transactions.running
                        onClicked: {
                            prepare.action = modelData;
                            prepare.snapshot = row.modelData.id;
                            prepare.load("prepare_named", {what: "snapshot", value: modelData.key, name: row.modelData.id});
                        }
                    }
                }
            }
        }
    }
}
