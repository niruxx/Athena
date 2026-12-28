import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A bordered area on the page: tables, lists, inspectors.
Rectangle {
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.View

    color: Kirigami.Theme.backgroundColor
    radius: Style.radiusLarge
    border.width: 1
    border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.14)
}
