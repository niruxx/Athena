import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    property var packages: []
    property var chosen: ({})
    readonly property var selected: Array.from(packages).filter((_, index) => chosen[index])

    title: i18nc("@title", "Choose Missing Packages")
    iconName: "document-import"
    subtitle: i18np("%1 missing package", "%1 missing packages", packages.length)
    status: selected.length > 0 ? i18np("%1 package selected", "%1 packages selected", selected.length) : ""
    actions: QQC2.Button {
        text: i18nc("@action:button", "Install Selected…")
        icon.name: "download"
        enabled: root.selected.length > 0 && !Transactions.running
        onClicked: Transactions.perform("install", root.selected)
    }
    QQC2.Label {
        text: i18n("Unavailable sources must be enabled first. Flatpak remotes must already exist. Select only packages you want to install.")
        wrapMode: Text.Wrap
        color: Kirigami.Theme.disabledTextColor
        Layout.fillWidth: true
    }
    Pane {
        visible: root.packages.length > 0
        clip: true
        Layout.fillWidth: true
        Layout.fillHeight: true
        ListView {
            anchors.fill: parent
            anchors.margins: 1
            model: root.packages
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            delegate: QQC2.CheckDelegate {
                required property var modelData
                required property int index
                readonly property bool available: modelData.source !== null && modelData.source !== undefined
                width: ListView.view.width - ListView.view.QQC2.ScrollBar.vertical.width
                enabled: available
                text: [modelData.name, modelData.sourceKey, modelData.repository, available ? "" : i18n("source unavailable")].filter(Boolean).join(" · ")
                checked: root.chosen[index] ?? false
                onToggled: root.chosen = Object.assign({}, root.chosen, {[index]: checked})
            }
        }
    }
    EmptyState {
        visible: root.packages.length === 0
        iconName: "checkmark"
        text: i18n("Nothing is missing")
        explanation: i18n("Every package on the list is already installed.")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
