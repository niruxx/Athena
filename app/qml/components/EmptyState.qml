import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root

    property alias text: message.text
    property alias explanation: message.explanation
    property string iconName
    property alias action: message.helpfulAction

    Kirigami.PlaceholderMessage {
        id: message
        anchors.centerIn: parent
        icon.name: root.iconName
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 26)
    }
}
