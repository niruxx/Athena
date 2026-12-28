import QtQuick

// Empty space that works like a title bar: drag it to move the window,
// double-click to maximize, right-click for the window's menu.
MouseArea {
    id: root

    required property var window
    property point origin

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    preventStealing: true
    onPressed: mouse => {
        origin = Qt.point(mouse.x, mouse.y);
        if (mouse.button === Qt.RightButton) {
            window.showWindowMenu(root, mouse.x, mouse.y);
        }
    }
    onPositionChanged: mouse => {
        if (mouse.buttons & Qt.LeftButton && Math.hypot(mouse.x - origin.x, mouse.y - origin.y) > Application.styleHints.startDragDistance) {
            window.startSystemMove();
        }
    }
    onDoubleClicked: mouse => {
        if (mouse.button === Qt.LeftButton) {
            window.toggleMaximized();
        }
    }
}
