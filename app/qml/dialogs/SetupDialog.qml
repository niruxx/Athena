import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// First-run setup: sources, preferences, and what finishing will change.
AppDialog {
    id: root

    readonly property var support: Store.system.support ?? ({})
    property bool flatpak: support.flatpak?.installed ?? false
    property bool snap: support.snap?.installed ?? false
    property int step: 0
    readonly property var changes: {
        const list = {};
        for (const [key, wanted] of [["flatpak", flatpak], ["snap", snap]]) {
            if (wanted !== (support[key]?.installed ?? false)) {
                list[key] = wanted ? "install" : "remove";
            }
        }
        return list;
    }
    function finish() {
        if (Object.keys(changes).length > 0) {
            // Setup is complete once the sources are.
            Transactions.named(Object.assign({what: "support"}, changes), i18n("Configure package sources"), i18n("Restart Athena afterwards to detect the new sources."), Object.values(changes).includes("remove"));
            waiting.enabled = true;
        } else {
            Settings.setupComplete = true;
            close();
        }
    }

    wide: 36
    tall: 33
    title: i18nc("@title:window", "Welcome to Athena")
    closePolicy: QQC2.Popup.NoAutoClose

    Connections {
        id: waiting
        enabled: false
        target: Transactions
        function onFinished(ok) {
            waiting.enabled = false;
            if (ok) {
                Settings.setupComplete = true;
                root.close();
            }
        }
    }
    component Step: QQC2.ScrollView {
        id: view
        default property alias content: column.data
        contentWidth: availableWidth
        ColumnLayout { id: column; width: view.availableWidth; spacing: Kirigami.Units.largeSpacing }
    }

    contentItem: StackLayout {
        currentIndex: root.step
        Step {
            Image {
                source: "qrc:/athena/io.github.niruxx.Athena.svg"
                sourceSize: Qt.size(Kirigami.Units.iconSizes.enormous, Kirigami.Units.iconSizes.enormous)
                Layout.alignment: Qt.AlignHCenter
                Accessible.ignored: true
            }
            QQC2.Label {
                text: i18n("One place for every package on your system: your distribution, Flatpak and Snap together.")
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            QQC2.Label {
                text: [Store.system.system].concat(Array.from(Store.sources).map(source => source.label)).filter(Boolean).join(" · ")
                color: Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Section {
                SectionRow { iconName: "search"; title: i18n("Discover and search everywhere"); subtitle: i18n("Browse apps with sizes and sources, or search every package manager at once.") }
                SectionRow { iconName: "system-software-update"; title: i18n("Updates in one place"); subtitle: i18n("See every pending update by source, then update everything or just what you choose.") }
                SectionRow { iconName: "security-high"; title: i18n("Safe by default"); subtitle: i18n("Every change is previewed first, AUR builds are reviewed, and Flatpak permissions are yours to edit.") }
            }
        }
        Step {
            Kirigami.Heading { text: i18n("Choose your sources"); level: 2 }
            QQC2.Label {
                text: i18n("Your distribution's package manager is detected automatically. Installing another source asks for your password.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Section {
                SwitchRow {
                    title: "Flatpak"
                    subtitle: i18n("Sandboxed desktop apps from Flathub, with permissions you control.")
                    active: root.flatpak
                    enabled: Boolean(root.support.flatpak?.installed || root.support.flatpak?.canInstall)
                    onRequested: active => root.flatpak = active
                }
                SwitchRow {
                    title: "Snap"
                    subtitle: i18n("Canonical's app store. Only shown in Athena when snapd is installed.")
                    active: root.snap
                    enabled: Boolean(root.support.snap?.installed || root.support.snap?.canInstall)
                    onRequested: active => root.snap = active
                }
                SwitchRow {
                    visible: Store.system.family === "arch"
                    title: i18n("Arch User Repository")
                    subtitle: i18n("Community packages. Every build is reviewed before it runs. Applies after a restart.")
                    active: Settings.aurEnabled
                    onRequested: active => Settings.aurEnabled = active
                }
            }
        }
        Step {
            Kirigami.Heading { text: i18n("Make it yours"); level: 2 }
            QQC2.Label { text: i18n("A few common choices. Everything else is in Preferences."); wrapMode: Text.Wrap; Layout.fillWidth: true }
            Section {
                SectionRow {
                    title: i18n("Colors")
                    QQC2.ComboBox {
                        readonly property var keys: ["default", "light", "dark", "athena"]
                        model: [i18n("Follow System"), i18n("Light"), i18n("Dark"), i18n("Athena")]
                        currentIndex: Math.max(0, keys.indexOf(Settings.colorScheme))
                        Accessible.name: i18n("Colors")
                        onActivated: index => Settings.colorScheme = keys[index]
                    }
                }
                SwitchRow { title: i18n("Close the progress window when a change succeeds"); active: Settings.closeOnSuccess; onRequested: active => Settings.closeOnSuccess = active }
                SwitchRow { title: i18n("Check for updates in the background"); subtitle: i18n("Get notified about pending updates while Athena is closed."); active: Settings.backgroundUpdates; onRequested: active => Settings.backgroundUpdates = active }
                SwitchRow { title: i18n("Check for Athena releases"); subtitle: i18n("Show a banner when a new version of Athena is out."); active: Settings.checkReleases; onRequested: active => Settings.checkReleases = active }
            }
        }
        Step {
            Kirigami.Heading { text: i18n("Ready to go"); level: 2 }
            QQC2.Label { text: i18n("Finish applies these choices. Anything that installs software asks for your password first."); wrapMode: Text.Wrap; Layout.fillWidth: true }
            Section {
                Repeater {
                    model: [["Flatpak", "flatpak", root.flatpak], ["Snap", "snap", root.snap]]
                    SectionRow {
                        required property var modelData
                        readonly property string change: root.changes[modelData[1]] ?? ""
                        title: modelData[0]
                        subtitle: change === "install" ? i18n("Will be installed") : change === "remove" ? i18n("Will be removed") : modelData[2] ? i18n("Already set up") : i18n("Not used")
                        iconName: change === "install" ? "list-add" : change === "remove" ? "list-remove" : modelData[2] ? "checkmark" : "dialog-cancel"
                    }
                }
                SectionRow { title: i18n("Restart Athena"); subtitle: i18n("New sources are detected the next time Athena starts."); iconName: "view-refresh" }
            }
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            text: i18nc("@action:button", "Skip")
            visible: root.step === 0
            onClicked: root.close()
        }
        QQC2.Button {
            text: i18nc("@action:button", "Back")
            icon.name: "go-previous"
            visible: root.step > 0
            onClicked: root.step--
        }
        AccentButton {
            text: root.step === 0 ? i18nc("@action:button", "Get Started") : root.step === 3 ? i18nc("@action:button", "Finish Setup") : i18nc("@action:button", "Continue")
            icon.name: root.step === 3 ? "dialog-ok-apply" : "go-next"
            focus: true
            enabled: !Transactions.running
            onClicked: root.step === 3 ? root.finish() : root.step++
        }
    }
}
