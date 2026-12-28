import QtQuick
import QtQuick.Controls as QQC2
import io.github.niruxx.athena

QQC2.ScrollView {
    id: root

    QQC2.ScrollBar.vertical: SlimBar {
        parent: root
        x: root.mirrored ? 0 : root.width - width
        y: root.topPadding
        height: root.availableHeight
        active: root.QQC2.ScrollBar.horizontal.active
    }
    QQC2.ScrollBar.horizontal: SlimBar {
        parent: root
        x: root.leftPadding
        y: root.height - height
        width: root.availableWidth
        active: root.QQC2.ScrollBar.vertical.active
    }
}
