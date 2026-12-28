import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.Menu {
    horizontalPadding: Kirigami.Units.smallSpacing
    verticalPadding: Kirigami.Units.smallSpacing
    transformOrigin: QQC2.Popup.Top
    background: PopupFrame {}
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.fast; easing.type: Easing.OutCubic }
        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Style.normal; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Style.fast; easing.type: Easing.OutCubic }
    }
}
