import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Behind menus and lists of choices.
Kirigami.ShadowedRectangle {
    implicitWidth: Kirigami.Units.gridUnit * 8
    radius: Style.radius + 2
    color: Kirigami.Theme.backgroundColor
    border.width: 1
    border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.18)
    shadow.size: Kirigami.Units.gridUnit
    shadow.yOffset: 3
    shadow.color: Qt.rgba(0, 0, 0, 0.3)
}
