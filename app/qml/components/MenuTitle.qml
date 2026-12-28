import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A menu's name in the menu bar.
QQC2.MenuBarItem {
    id: root

    background: Rectangle {
        implicitHeight: Style.control
        radius: Style.radius
        color: Qt.alpha(Kirigami.Theme.textColor, root.down ? 0.16 : root.highlighted || root.hovered ? 0.09 : 0)
        Behavior on color { ColorFade {} }
    }
    contentItem: QQC2.Label {
        text: root.Kirigami.MnemonicData.richTextLabel
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        Accessible.ignored: true
    }
}
