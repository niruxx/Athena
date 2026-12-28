import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Rounds a rectangular item by painting what's around it over its corners.
Shape {
    id: root

    property real radius: Style.radiusLarge
    property color color: Kirigami.Theme.backgroundColor

    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillColor: root.color
        PathSvg {
            readonly property real w: root.width
            readonly property real h: root.height
            readonly property real r: Math.min(root.radius, w / 2, h / 2)
            path: w > 0 && h > 0 ? `M0 0H${r}A${r} ${r} 0 0 0 0 ${r}Z M${w} 0V${r}A${r} ${r} 0 0 0 ${w - r} 0Z M${w} ${h}H${w - r}A${r} ${r} 0 0 0 ${w} ${h - r}Z M0 ${h}V${h - r}A${r} ${r} 0 0 0 ${r} ${h}Z` : ""
        }
    }
}
