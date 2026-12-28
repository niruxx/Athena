import QtQuick

// Handles to resize a window without a frame.
Item {
    id: root

    required property var window
    property int grip: 4

    Repeater {
        model: [
            {edges: Qt.TopEdge, shape: Qt.SizeVerCursor}, {edges: Qt.BottomEdge, shape: Qt.SizeVerCursor},
            {edges: Qt.LeftEdge, shape: Qt.SizeHorCursor}, {edges: Qt.RightEdge, shape: Qt.SizeHorCursor},
            {edges: Qt.TopEdge | Qt.LeftEdge, shape: Qt.SizeFDiagCursor}, {edges: Qt.BottomEdge | Qt.RightEdge, shape: Qt.SizeFDiagCursor},
            {edges: Qt.TopEdge | Qt.RightEdge, shape: Qt.SizeBDiagCursor}, {edges: Qt.BottomEdge | Qt.LeftEdge, shape: Qt.SizeBDiagCursor}
        ]
        MouseArea {
            required property var modelData
            readonly property int edges: modelData.edges
            readonly property bool beside: (edges & (Qt.LeftEdge | Qt.RightEdge)) !== 0
            readonly property bool above: (edges & (Qt.TopEdge | Qt.BottomEdge)) !== 0
            readonly property int size: beside && above ? root.grip * 2 : root.grip
            width: beside ? size : root.width
            height: above ? size : root.height
            x: edges & Qt.RightEdge ? root.width - width : 0
            y: edges & Qt.BottomEdge ? root.height - height : 0
            cursorShape: modelData.shape
            onPressed: root.window.startSystemResize(edges)
        }
    }
}
