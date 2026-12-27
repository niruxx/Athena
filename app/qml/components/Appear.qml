import QtQuick
import org.kde.kirigami as Kirigami

// Fades `target` in. Call restart() when what it shows has been replaced.
NumberAnimation {
    property: "opacity"
    from: 0
    to: 1
    duration: Kirigami.Units.longDuration
    easing.type: Easing.OutCubic
}
