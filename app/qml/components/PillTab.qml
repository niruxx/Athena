import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.TabButton {
    id: root

    implicitHeight: Style.control
    background: Rectangle {
        function updateItem() {}

        radius: Style.radius
        color: root.checked ? Qt.alpha(Kirigami.Theme.highlightColor, 0.26) : Qt.alpha(Kirigami.Theme.textColor, root.hovered ? 0.09 : 0)
        Behavior on color { ColorFade {} }
        FocusRing { shown: root.visualFocus; inset: 0 }
    }
    contentItem: QQC2.Label {
        text: root.Kirigami.MnemonicData.richTextLabel
        font.weight: root.checked ? Font.DemiBold : Font.Medium
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        Accessible.ignored: true
    }
}
