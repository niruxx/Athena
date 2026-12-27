import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    required property string name
    property string icon
    readonly property var info: snap.value ?? ({})

    function run(title: string, body: string, action: string, name: string, argument: string) {
        Transactions.named({what: "snap", value: action, name: name, argument: argument ?? ""}, title, body);
    }

    iconName: "snap-store"
    subtitle: [info.version, info.channel ? i18n("Channel %1", info.channel) : "", info.publisher ? i18n("By %1", info.publisher) : ""].filter(Boolean).join(" · ")
    loading: snap.loading && !snap.loaded
    function reload() { snap.load("snap", {name: root.name}); }
    Component.onCompleted: reload()
    Connections {
        target: Store
        function onPackagesChanged() { root.reload(); }
    }
    Request { id: snap }

    QQC2.Label {
        visible: text !== ""
        text: root.info.summary ?? ""
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    Kirigami.InlineMessage {
        visible: root.info.classic ?? false
        type: Kirigami.MessageType.Warning
        text: i18n("Classic confinement: this snap can access the host like a traditional application.")
        Layout.fillWidth: true
    }
    Section {
        title: i18n("Channel and revisions")
        SectionRow {
            title: i18n("Channel")
            subtitle: i18n("Follow another release track, such as latest/stable or latest/edge.")
            QQC2.TextField {
                id: channel
                placeholderText: root.info.channel || "latest/stable"
                Accessible.name: i18n("Channel")
            }
            QQC2.Button {
                text: i18nc("@action:button", "Switch…")
                enabled: channel.text.trim() !== "" && !Transactions.running
                onClicked: root.run(i18n("Switch Snap channel?"), i18n("Refreshes this snap from the selected channel."), "channel", root.name, channel.text.trim())
            }
        }
        SectionRow {
            title: i18n("Previous revision")
            subtitle: i18n("Roll back to the revision installed before the last refresh.")
            QQC2.Button { text: i18nc("@action:button", "Revert…"); enabled: !Transactions.running; onClicked: root.run(i18n("Revert to the previous revision?"), "", "revert", root.name) }
        }
        SectionRow {
            title: i18n("Enabled")
            subtitle: i18n("Allow the snap's apps and services to run, or stop them without removing their data.")
            QQC2.Button { text: i18nc("@action:button", "Enable…"); enabled: !Transactions.running; onClicked: root.run(i18n("Enable this snap?"), "", "enable", root.name) }
            QQC2.Button { text: i18nc("@action:button", "Disable…"); enabled: !Transactions.running; onClicked: root.run(i18n("Disable this snap?"), i18n("Its data stays."), "disable", root.name) }
        }
    }
    Section {
        title: i18n("Interfaces")
        description: i18n("Connecting an interface grants the snap additional host access.")
        Repeater {
            model: root.info.connections ?? []
            SectionRow {
                id: connection
                required property var modelData
                title: modelData.interface
                subtitle: i18nc("plug → slot", "%1 → %2", modelData.plug, modelData.slot)
                iconName: modelData.connected ? "network-connect" : "network-disconnect"
                QQC2.Button {
                    text: i18nc("@action:button", "Disconnect…")
                    enabled: connection.modelData.connected && !Transactions.running
                    onClicked: root.run(i18n("Disconnect this interface?"), "", "disconnect", connection.modelData.plug)
                }
            }
        }
        SectionRow {
            title: i18n("Connect interface")
            QQC2.TextField { id: plug; placeholderText: i18n("Plug (snap:plug)"); Accessible.name: i18n("Plug") }
            QQC2.TextField { id: slot; placeholderText: i18n("Slot (snap:slot or :slot)"); Accessible.name: i18n("Slot") }
            QQC2.Button {
                text: i18nc("@action:button", "Connect…")
                enabled: plug.text.trim() !== "" && !Transactions.running
                onClicked: root.run(i18n("Connect this interface?"), i18n("Grants the snap access through this interface."), "connect", plug.text.trim(), slot.text.trim())
            }
        }
    }
    Section {
        title: i18n("Snap information")
        actions: QQC2.Button {
            id: showRaw
            text: checked ? i18nc("@action:button", "Hide") : i18nc("@action:button", "Show")
            checkable: true
        }
        TextPane {
            label: i18n("Snap information")
            visible: showRaw.checked
            text: root.info.info ?? ""
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 18
        }
    }
}
