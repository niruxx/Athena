import QtQuick
import org.kde.kirigami as Kirigami

// How a color changes under the pointer: "Behavior on color { ColorFade {} }".
// Durations are Kirigami's everywhere, so they follow the desktop's animation speed.
ColorAnimation {
    duration: Kirigami.Units.shortDuration
    easing.type: Easing.OutCubic
}
