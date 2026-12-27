import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A bordered area on the page: tables, lists, inspectors.
Rectangle {
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.View

    color: Kirigami.Theme.backgroundColor
    radius: Style.radius
    border.width: 1
    border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
}
