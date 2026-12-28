import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Around something to type in.
Rectangle {
    property bool active: false

    implicitHeight: Style.control
    radius: Style.radius
    color: Kirigami.Theme.backgroundColor
    border.width: active ? 2 : 1
    border.color: active ? Kirigami.Theme.focusColor : Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.18)
    Behavior on border.color { ColorFade {} }
}
