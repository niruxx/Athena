import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    id: root

    readonly property var support: Store.system.support ?? ({})

    wide: 46
    tall: 38
    title: i18nc("@title:window", "Preferences")
    closeButton: true
    padding: 0

    component Toggle: SwitchRow {
        required property string setting
        active: Settings[setting] ?? false
        onRequested: active => Settings[setting] = active
    }
    component Choice: SectionRow {
        id: choice
        required property string setting
        property var options: []
        DropDown {
            model: choice.options
            textRole: "label"
            valueRole: "key"
            currentIndex: Math.max(0, choice.options.findIndex(option => option.key === Settings[choice.setting]))
            Accessible.name: choice.title
            onActivated: Settings[choice.setting] = currentValue
        }
    }

    contentItem: ColumnLayout {
        spacing: 0
        QQC2.TabBar {
            id: tabs
            background: null
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            Layout.leftMargin: Kirigami.Units.gridUnit
            Layout.rightMargin: Kirigami.Units.gridUnit
            PillTab { text: i18nc("@title:tab", "General") }
            PillTab { text: i18nc("@title:tab", "Transactions") }
            PillTab { text: i18nc("@title:tab", "Sources") }
            PillTab { text: i18nc("@title:tab", "Background") }
        }
        ScrollArea {
            id: scroll
            contentWidth: availableWidth
            Layout.fillWidth: true
            Layout.fillHeight: true
            StackLayout {
                width: scroll.availableWidth
                currentIndex: tabs.currentIndex
                component Tab: ColumnLayout {
                    default property alias content: inner.data
                    ColumnLayout {
                        id: inner
                        spacing: Kirigami.Units.gridUnit
                        Layout.fillWidth: true
                        Layout.margins: Kirigami.Units.gridUnit
                    }
                    Item { Layout.fillHeight: true }
                }
                Tab {
                    Section {
                        title: i18n("Appearance")
                        Choice {
                            title: i18n("Colors")
                            subtitle: i18n("Fonts, icons and controls always follow your desktop.")
                            setting: "colorScheme"
                            options: [{key: "default", label: i18n("Follow System")}, {key: "light", label: i18n("Light")}, {key: "dark", label: i18n("Dark")}, {key: "athena", label: i18n("Athena")}]
                        }
                        Toggle { title: i18n("Compact rows"); setting: "compactRows" }
                        Toggle { title: i18n("Show architecture"); setting: "showArchitecture" }
                        Toggle { title: i18n("Show size"); setting: "showSize" }
                    }
                    Section {
                        title: i18n("Everyday use")
                        Choice {
                            title: i18n("Start on page")
                            setting: "startPage"
                            options: [
                                {key: "home", label: i18nc("@title", "Home")}, {key: "discover", label: i18nc("@title", "Discover")}, {key: "search", label: i18nc("@title", "Search")},
                                {key: "installed", label: i18nc("@title", "Installed")}, {key: "updates", label: i18nc("@title", "Updates")}, {key: "history", label: i18nc("@title", "History")},
                                {key: "repositories", label: i18nc("@title", "Repositories")}, {key: "flatpak", label: i18nc("@title", "Flatpak")}, {key: "snap", label: i18nc("@title", "Snap")},
                                {key: "arch", label: i18nc("@title", "Mirrors & Build Tools")}, {key: "tools", label: i18nc("@title", "Tools")}, {key: "news", label: i18nc("@title", "News")}
                            ]
                        }
                        Toggle { title: i18n("Check for Athena updates on startup"); setting: "checkReleases" }
                    }
                    Section {
                        title: i18n("Support")
                        SectionRow {
                            title: i18n("Report an issue")
                            PushButton { text: i18nc("@action:button", "Open GitHub"); icon.name: "internet-services"; onClicked: Store.openUrl("https://github.com/niruxx/Athena/issues") }
                        }
                    }
                }
                Tab {
                    Section {
                        title: i18n("Running")
                        Toggle { title: i18n("Close the progress window when a change succeeds"); setting: "closeOnSuccess" }
                        Toggle {
                            title: i18n("Run transactions without asking")
                            subtitle: i18n("AUR build reviews, unread Arch news and deleting files always ask.")
                            setting: "skipConfirmations"
                        }
                        Toggle {
                            title: i18n("Take one system snapshot before each transaction batch")
                            subtitle: i18n("Needs Snapper or Timeshift. Without one, transactions won't start.")
                            setting: "snapshotBeforeTransactions"
                        }
                    }
                    Section {
                        title: i18n("Log")
                        SectionRow {
                            title: i18n("Log folder")
                            subtitle: i18n("Leave empty to keep no log.")
                            TextBox {
                                id: logFolder
                                text: Settings.logFolder
                                Accessible.name: i18n("Log folder")
                                onEditingFinished: Settings.logFolder = text.trim()
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 13
                            }
                            ToolbarButton { text: i18nc("@action:button", "Choose…"); icon.name: "folder-open"; onClicked: folder.open() }
                            FolderDialog { id: folder; onAccepted: { Settings.logFolder = Store.localPath(selectedFolder); logFolder.text = Settings.logFolder; } }
                        }
                        Choice {
                            title: i18n("Logging level")
                            setting: "logLevel"
                            options: [{key: "error", label: i18n("Only failures")}, {key: "info", label: i18n("Results")}, {key: "debug", label: i18n("Everything")}]
                        }
                    }
                }
                Tab {
                    Section {
                        title: i18n("Package sources")
                        description: i18n("Restart Athena after changing source support.")
                        Repeater {
                            model: [{key: "flatpak", name: "Flatpak"}, {key: "snap", name: "Snap"}]
                            SectionRow {
                                id: source
                                required property var modelData
                                readonly property var support: root.support[modelData.key] ?? ({})
                                title: i18n("%1 support", modelData.name)
                                subtitle: support.installed ? i18n("Installed") : i18n("Not installed")
                                PushButton {
                                    text: source.support.installed ? i18nc("@action:button", "Remove…") : i18nc("@action:button", "Install…")
                                    enabled: !Transactions.running && Boolean(source.support.installed ? source.support.canRemove : source.support.canInstall)
                                    onClicked: {
                                        const remove = source.support.installed;
                                        root.close();
                                        Transactions.named({what: "support", [source.modelData.key]: remove ? "remove" : "install"},
                                            remove ? i18n("Remove %1 support?", source.modelData.name) : i18n("Install %1 support?", source.modelData.name),
                                            i18n("The system package manager changes source support. Restart Athena afterwards."), remove);
                                    }
                                }
                            }
                        }
                        Toggle { title: i18n("Show Flatpak"); subtitle: i18n("In navigation and search. Applies after a restart."); setting: "flatpakEnabled"; enabled: root.support.flatpak?.installed ?? false }
                        Toggle { title: i18n("Show Snap"); subtitle: i18n("In navigation and search. Applies after a restart."); setting: "snapEnabled"; enabled: root.support.snap?.installed ?? false }
                        Toggle { visible: Store.system.family === "arch"; title: i18n("Arch User Repository"); subtitle: i18n("Every build requires a review. Applies after a restart."); setting: "aurEnabled" }
                    }
                    Section {
                        title: i18n("Metadata")
                        SectionRow {
                            title: i18n("DNF metadata expiry")
                            subtitle: i18n("In hours. Applies after a restart.")
                            QQC2.SpinBox { from: 0; to: 8760; value: Settings.dnfMetadataHours; editable: true; Accessible.name: i18n("DNF metadata expiry in hours"); onValueModified: Settings.dnfMetadataHours = value }
                        }
                    }
                    PushButton {
                        text: i18nc("@action:button", "Run First-Time Setup Again")
                        icon.name: "tools-wizard"
                        onClicked: { root.close(); Nav.dialog("SetupDialog"); }
                    }
                }
                Tab {
                    Section {
                        title: i18n("Update checks")
                        Toggle {
                            title: i18n("Check package updates in the background")
                            subtitle: i18n("Asks your desktop for permission and starts at login. Closing Athena keeps checks running; Quit stops them.")
                            setting: "backgroundUpdates"
                        }
                        SectionRow {
                            title: i18n("Check interval")
                            subtitle: i18n("In minutes.")
                            QQC2.SpinBox { from: 15; to: 1440; stepSize: 15; value: Settings.updateCheckMinutes; editable: true; Accessible.name: i18n("Check interval in minutes"); onValueModified: Settings.updateCheckMinutes = value }
                        }
                    }
                }
            }
        }
    }
}
