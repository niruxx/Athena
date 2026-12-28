import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.ProgressBar {
    id: root

    topInset: 0
    bottomInset: 0
    implicitHeight: Kirigami.Units.smallSpacing * 1.5
    background: Rectangle {
        radius: height / 2
        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.16)
    }
    contentItem: Item {
        clip: true
        Rectangle {
            id: bar
            // Where the bar is on its way across, when the end isn't known.
            property real travel: 0
            height: parent.height
            radius: height / 2
            color: Kirigami.Theme.highlightColor
            width: root.indeterminate ? parent.width * 0.3 : Math.max(height, root.visualPosition * parent.width)
            x: root.indeterminate ? (parent.width + width) * travel - width : 0
            Behavior on width { enabled: !root.indeterminate; NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
            NumberAnimation on travel {
                running: root.indeterminate && root.visible
                loops: Animation.Infinite
                from: 0
                to: 1
                duration: 1400
                easing.type: Easing.InOutSine
            }
        }
    }
}
