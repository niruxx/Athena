import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Permissions and data of one Flatpak application.
ScrollPage {
    id: root

    required property string app
    property string icon
    readonly property var current: permissions.value ?? ({})
    readonly property var known: [
        ["shared", "network", i18n("Network"), i18n("Access the internet and local network")],
        ["shared", "ipc", i18n("IPC"), i18n("Share host interprocess communication")],
        ["sockets", "wayland", i18n("Wayland"), i18n("Display windows using Wayland")],
        ["sockets", "x11", i18n("X11"), i18n("Access the X server, including other X11 windows")],
        ["sockets", "fallback-x11", i18n("X11 fallback"), i18n("Use X11 when Wayland is unavailable")],
        ["sockets", "pulseaudio", i18n("Audio"), i18n("Play and record audio")],
        ["sockets", "session-bus", i18n("Session bus"), i18n("Unrestricted session D-Bus access")],
        ["sockets", "system-bus", i18n("System bus"), i18n("Unrestricted system D-Bus access")],
        ["sockets", "ssh-auth", i18n("SSH agent"), i18n("Access the SSH authentication agent")],
        ["sockets", "gpg-agent", i18n("GPG agent"), i18n("Access the GPG agent")],
        ["sockets", "pcsc", i18n("Smart cards"), i18n("Access smart-card readers")],
        ["sockets", "cups", i18n("Printing"), i18n("Access the print server")],
        ["devices", "dri", i18n("GPU"), i18n("Access graphics acceleration devices")],
        ["devices", "all", i18n("All devices"), i18n("Access all host devices")],
        ["devices", "kvm", i18n("Virtual machines"), i18n("Access hardware virtualization")],
        ["devices", "shm", i18n("Shared memory devices"), i18n("Access shared-memory devices")],
        ["features", "devel", i18n("Development"), i18n("Permit debugging and tracing")],
        ["features", "multiarch", i18n("Multiple architectures"), i18n("Run binaries for other architectures")],
        ["features", "bluetooth", i18n("Bluetooth"), i18n("Access Bluetooth sockets")],
        ["features", "canbus", i18n("CAN bus"), i18n("Access CAN bus sockets")],
        ["features", "per-app-dev-shm", i18n("Private shared memory"), i18n("Use private application shared memory")]
    ]
    readonly property var broad: ["x11", "session-bus", "system-bus", "all", "devel", "kvm"]

    // The known switches of a kind, and any other Flatpak reports.
    function switches(kind: string): var {
        const list = known.filter(entry => entry[0] === kind);
        for (const key of Array.from(current[kind] ?? [])) {
            if (!list.some(entry => entry[1] === key)) {
                list.push([kind, key, key, i18n("Permission reported by Flatpak")]);
            }
        }
        return list;
    }

    subtitle: app
    iconName: "preferences-security"
    loading: permissions.loading && !permissions.loaded
    function reload() {
        permissions.load("permissions", {app: root.app});
        details.load("flatpak_data", {app: root.app});
    }
    Component.onCompleted: reload()

    Request { id: permissions }
    Request { id: details }
    Request {
        id: change
        onDone: root.reload()
        onFailed: error => {
            Store.toast(i18n("Could not change permissions: %1", error));
            root.reload();
        }
    }
    Request {
        id: clear
        onDone: {
            Store.toast(i18n("Application data removed."));
            root.reload();
        }
        onFailed: error => Store.toast(error)
    }
    actions: QQC2.Button {
        text: i18nc("@action:button", "Reset Overrides…")
        icon.name: "edit-undo"
        enabled: !change.loading && permissions.error === ""
        onClicked: Nav.preview(i18n("Reset permissions of %1?", root.title), i18n("Removes every permission change you made for this app and returns to what its developer asked for."),
            i18nc("@action:button", "Reset"), () => change.load("permission_reset", {app: root.app}))
    }

    Kirigami.InlineMessage {
        visible: permissions.error !== ""
        type: Kirigami.MessageType.Error
        text: i18n("Could not read permissions: %1", permissions.error)
        Layout.fillWidth: true
    }
    QQC2.Label {
        visible: permissions.error === ""
        text: i18n("Changes are saved as user overrides. Restart the application to apply them.")
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    Section {
        title: i18n("Application data")
        SectionRow {
            title: i18n("Data folder")
            subtitle: details.value?.[0] ? i18nc("path · size", "%1 · %2", details.value[0].path, details.value[0].size) : details.error || i18n("Checking…")
            iconName: "folder"
            QQC2.Button {
                text: i18nc("@action:button", "Open")
                enabled: details.value?.[0]?.hasData ?? false
                onClicked: Store.openFolder(details.value[0].path)
            }
            QQC2.Button {
                text: i18nc("@action:button", "Clear…")
                icon.name: "edit-delete"
                enabled: (details.value?.[0]?.hasData ?? false) && !clear.loading
                onClicked: Nav.preview(i18n("Delete data of %1?", root.title),
                    i18n("Permanently removes this app's saved files and settings. Close the app first.") + "\n\n" + details.value[0].path + "  (" + details.value[0].size + ")",
                    i18nc("@action:button", "Delete"), () => clear.load("flatpak_clear", {app: root.app, leftovers: false}))
            }
        }
    }
    Repeater {
        model: permissions.error !== "" ? [] : [
            ["shared", i18n("Network"), i18n("Internet and interprocess communication")],
            ["sockets", i18n("Display, sound and services"), i18n("Sockets the app can connect to")],
            ["devices", i18n("Devices"), i18n("Hardware the app can open")],
            ["features", i18n("Advanced"), i18n("Low-level sandbox features")]
        ]
        Section {
            id: section
            required property var modelData
            title: modelData[1]
            description: modelData[2]
            Repeater {
                model: root.switches(section.modelData[0])
                SwitchRow {
                    required property var modelData
                    readonly property bool risky: root.broad.includes(modelData[1])
                    title: modelData[2]
                    subtitle: risky ? i18nc("explanation, warning", "%1. Broad access outside the sandbox.", modelData[3]) : modelData[3]
                    iconName: risky ? "data-warning" : ""
                    active: Array.from(root.current[modelData[0]] ?? []).includes(modelData[1])
                    enabled: !change.loading
                    onRequested: active => change.load("permission_set", {app: root.app, kind: modelData[0], key: modelData[1], enabled: active})
                }
            }
        }
    }
    Section {
        visible: permissions.error === ""
        title: i18n("Folders, services and environment")
        description: i18n("Folders like ~/Documents or home:ro, D-Bus names, and environment variables.")
        Repeater {
            model: root.current.resources ?? []
            SectionRow {
                id: resource
                required property var modelData
                title: modelData.value
                subtitle: grant.kinds.find(kind => kind.key === modelData.kind)?.label ?? modelData.kind
                iconName: modelData.broad ? "data-warning" : ""
                warning: modelData.broad
                QQC2.Button {
                    text: i18nc("@action:button", "Revoke")
                    Accessible.name: i18nc("@action:button", "Revoke %1", resource.modelData.value)
                    enabled: !change.loading
                    onClicked: change.load("permission_revoke", {app: root.app, kind: resource.modelData.kind, value: resource.modelData.value})
                }
            }
        }
        SectionRow {
            id: grant
            readonly property var kinds: [
                {key: "filesystem", label: i18n("Folder")}, {key: "session talk", label: i18n("Session service: talk")}, {key: "session own", label: i18n("Session service: own")},
                {key: "system talk", label: i18n("System service: talk")}, {key: "system own", label: i18n("System service: own")}, {key: "environment", label: i18n("Environment variable")}
            ]
            title: i18n("Grant access")
            QQC2.ComboBox {
                id: kind
                model: grant.kinds
                textRole: "label"
                valueRole: "key"
                Accessible.name: i18n("Kind of access")
            }
            QQC2.TextField {
                id: value
                placeholderText: ({filesystem: "~/Documents:ro", environment: "KEY=value"})[kind.currentValue] ?? "org.example.Service"
                Accessible.name: i18n("Value")
                onAccepted: add.clicked()
                Layout.preferredWidth: Kirigami.Units.gridUnit * 13
            }
            QQC2.Button {
                id: add
                text: i18nc("@action:button", "Grant")
                enabled: value.text.trim() !== "" && !change.loading
                onClicked: {
                    change.load("permission_grant", {app: root.app, kind: kind.currentValue, value: value.text});
                    value.clear();
                }
            }
        }
    }
}
