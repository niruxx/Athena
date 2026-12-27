import QtQuick
import QtQuick.Controls as QQC2
import io.github.niruxx.athena

// Install, or open what's installed. With several sources, a menu picks one.
AccentButton {
    id: root

    required property var record
    readonly property var offers: record.offers ?? []
    readonly property var offer: Nav.offer(record)
    readonly property bool installed: record.installed ?? false
    readonly property bool canOpen: installed && DesktopIndex.revision >= 0 && DesktopIndex.canOpen(offer.name)

    text: !installed ? i18nc("@action:button", "Install") : canOpen ? i18nc("@action:button", "Open") : i18nc("@info:status", "Installed")
    icon.name: !installed ? "download" : canOpen ? "media-playback-start" : "checkmark"
    filled: !installed
    enabled: (!installed || canOpen) && !Transactions.running
    Accessible.name: i18nc("@action:button accessible name: action, application", "%1: %2", text, record.title ?? "")

    onClicked: {
        if (canOpen) {
            DesktopIndex.open(offer.name);
        } else if (offers.length > 1) {
            menu.popup(root, 0, root.height);
        } else {
            Transactions.perform("install", [offer]);
        }
    }

    QQC2.Menu {
        id: menu
        Instantiator {
            model: menu.visible ? root.offers : []
            delegate: QQC2.MenuItem {
                required property var modelData
                text: i18nc("@action:inmenu %1 is a source, %2 a repository", "%1 (%2)", Store.sourceLabel(modelData.source), modelData.repository || modelData.name)
                onTriggered: Transactions.perform("install", [Object.assign({}, modelData, {title: root.record.title})])
            }
            onObjectAdded: (index, object) => menu.insertItem(index, object)
            onObjectRemoved: (index, object) => menu.removeItem(object)
        }
    }
}
