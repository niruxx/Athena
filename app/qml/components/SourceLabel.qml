import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Where a package comes from.
RowLayout {
    id: root

    property string sourceKey
    property string label

    function iconFor(key: string): string {
        switch (key) {
        case "flatpak": return "flatpak-discover";
        case "snap": return "snap-store";
        case "aur": return "user-group-new";
        default: return "package-x-generic-symbolic";
        }
    }
    spacing: Kirigami.Units.smallSpacing

    Kirigami.Icon {
        source: root.iconFor(root.sourceKey)
        fallback: "package-x-generic-symbolic"
        implicitWidth: Kirigami.Units.iconSizes.small
        implicitHeight: Kirigami.Units.iconSizes.small
    }
    QQC2.Label {
        text: root.label
        color: Kirigami.Theme.disabledTextColor
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
}
