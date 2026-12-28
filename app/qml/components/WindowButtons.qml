import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Minimize, maximize and close, in the order the desktop uses.
Row {
    id: root

    property var names: []
    required property var window
    readonly property bool maximized: window.maximized

    spacing: 2
    visible: names.length > 0
    opacity: window.active ? 1 : 0.55
    Behavior on opacity { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }

    Repeater {
        model: root.names
        QQC2.AbstractButton {
            id: button
            required property string modelData
            readonly property bool closes: modelData === "close"
            readonly property color ink: closes && hovered ? "white" : Kirigami.Theme.textColor

            implicitWidth: Style.control
            implicitHeight: Style.control
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            Accessible.role: Accessible.Button
            Accessible.name: closes ? i18nc("@action:button window", "Close Window") : modelData === "minimize" ? i18nc("@action:button window", "Minimize")
                : root.maximized ? i18nc("@action:button window", "Restore") : i18nc("@action:button window", "Maximize")
            onClicked: closes ? root.window.close() : modelData === "minimize" ? root.window.showMinimized() : root.window.toggleMaximized()

            background: Rectangle {
                radius: Style.radius
                color: button.closes && button.hovered ? Qt.darker("#c8485a", button.down ? 1.15 : 1) : Qt.alpha(Kirigami.Theme.textColor, button.down ? 0.16 : button.hovered ? 0.09 : 0)
                Behavior on color { ColorFade {} }
            }
            contentItem: Item {
                Shape {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    scale: Kirigami.Units.gridUnit * 1.1 / 24
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: button.ink
                        strokeWidth: 1.6
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg {
                            path: button.closes ? "M6.5 6.5L17.5 17.5M17.5 6.5L6.5 17.5"
                                : button.modelData === "minimize" ? "M7 12.5H17"
                                : root.maximized ? "M7.9 9.5H13.1A1.4 1.4 0 0 1 14.5 10.9V16.1A1.4 1.4 0 0 1 13.1 17.5H7.9A1.4 1.4 0 0 1 6.5 16.1V10.9A1.4 1.4 0 0 1 7.9 9.5ZM9.5 9.5V8A1.5 1.5 0 0 1 11 6.5H16A1.5 1.5 0 0 1 17.5 8V13A1.5 1.5 0 0 1 16 14.5H14.5"
                                : "M8.6 7H15.4A1.6 1.6 0 0 1 17 8.6V15.4A1.6 1.6 0 0 1 15.4 17H8.6A1.6 1.6 0 0 1 7 15.4V8.6A1.6 1.6 0 0 1 8.6 7Z"
                        }
                    }
                }
            }
        }
    }
}
