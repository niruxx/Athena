import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.MenuItem {
    id: root

    verticalPadding: Kirigami.Units.smallSpacing * 1.5
    background: Rectangle {
        implicitWidth: Kirigami.Units.gridUnit * 8
        radius: Style.radiusSmall
        // The desktop style's text is highlighted while pressed.
        color: root.pressed ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, root.highlighted ? 0.1 : 0)
    }
}
