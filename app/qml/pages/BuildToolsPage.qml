import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

ScrollPage {
    id: root

    readonly property bool isArch: Store.system.family === "arch"

    title: i18nc("@title", "Mirrors & Build Tools")
    iconName: "run-build"

    Section {
        title: i18n("Repository mirrors")
        SectionRow {
            visible: root.isArch
            title: i18n("Rank mirrors")
            subtitle: i18n("Compare download performance and review the proposed mirror list before saving it.")
            iconName: "network-server"
            QQC2.Button { text: i18nc("@action:button", "Preview…"); onClicked: Nav.dialog("MirrorDialog") }
        }
        SectionRow {
            visible: Store.sourceIndex("dnf") >= 0
            title: i18n("Fastest DNF mirror")
            subtitle: i18n("Let DNF select a mirror based on connection speed.")
            iconName: "network-server"
            QQC2.Button {
                text: i18nc("@action:button", "Enable…")
                enabled: !Transactions.running
                onClicked: Transactions.named({what: "fastest_mirror"}, i18n("Enable the fastest mirror?"), i18n("Saves DNF's fastestmirror option."))
            }
        }
    }
    Section {
        visible: root.isArch
        title: i18n("Inspect package sources")
        description: i18n("Read build files without executing them.")
        SectionRow {
            title: i18n("Build files")
            subtitle: i18n("Open a package's PKGBUILD and accompanying sources.")
            iconName: "text-x-script"
            QQC2.TextField {
                id: name
                placeholderText: i18n("Package name")
                Accessible.name: placeholderText
                onAccepted: view.clicked()
            }
            QQC2.CheckBox { id: aur; text: i18nc("@option:check", "From the AUR") }
            QQC2.Button {
                id: view
                text: i18nc("@action:button", "View…")
                enabled: name.text.trim() !== ""
                onClicked: if (enabled) Nav.dialog("BuildFilesDialog", {name: name.text.trim(), aur: aur.checked})
            }
        }
    }
    Section {
        visible: root.isArch
        title: i18n("Optional AUR helpers")
        description: i18n("Athena reviews and builds packages directly with makepkg. Helpers are separate from that.")
        Repeater {
            model: ["paru", "yay"]
            SectionRow {
                id: helper
                required property string modelData
                readonly property bool present: Store.installed.count > 0 && Store.installed.find(modelData) >= 0
                title: modelData
                subtitle: present ? i18n("Installed") : i18n("Not installed")
                iconName: "utilities-terminal"
                QQC2.Button {
                    text: helper.present ? i18nc("@action:button", "Review Update…") : i18nc("@action:button", "Review and Install…")
                    enabled: !Transactions.running
                    onClicked: Nav.dialog("AurReviewDialog", {names: [helper.modelData]})
                }
                QQC2.Button {
                    text: i18nc("@action:button", "Remove…")
                    enabled: helper.present && !Transactions.running
                    onClicked: Transactions.perform("remove", [{source: Store.sourceIndex("pacman"), sourceKey: "pacman", name: helper.modelData}])
                }
            }
        }
    }
}
