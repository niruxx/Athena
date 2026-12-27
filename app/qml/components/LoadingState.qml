import QtQuick
import org.kde.kirigami as Kirigami

Item {
    property string text: i18nc("@info:progress", "Loading…")

    Kirigami.LoadingPlaceholder {
        anchors.centerIn: parent
        text: parent.text
    }
}
