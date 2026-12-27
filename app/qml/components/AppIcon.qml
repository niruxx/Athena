import QtQuick
import org.kde.kirigami as Kirigami

// An application's icon from the catalog, or the desktop's own icon for it.
Item {
    id: root

    property string source
    property string name
    property int size: Kirigami.Units.iconSizes.medium
    property string fallback: "package-x-generic"

    implicitWidth: size
    implicitHeight: size
    Accessible.ignored: true

    Image {
        id: image
        anchors.fill: parent
        source: root.source !== "" ? "image://athena/icon/" + encodeURIComponent(root.source) : ""
        sourceSize: Qt.size(root.size * Screen.devicePixelRatio, root.size * Screen.devicePixelRatio)
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        visible: status === Image.Ready
    }
    Kirigami.Icon {
        anchors.fill: parent
        visible: image.status !== Image.Ready
        source: root.name !== "" ? root.name : root.fallback
        fallback: root.fallback
    }
}
