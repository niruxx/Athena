import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The destinations, in groups. Collapsed, only their icons.
Rectangle {
    id: root

    // [{title, items: [action with `key`]}]
    property var model: []
    property string current
    property var badges: ({})
    property bool collapsed: false
    // From 0, only icons, to 1, as it opens and closes.
    property real unfolded: collapsed ? 0 : 1
    Behavior on unfolded { NumberAnimation { duration: Style.slow; easing.type: Easing.OutCubic } }
    signal collapseRequested(bool collapse)

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.035)
    clip: true
    Accessible.role: Accessible.PageTabList
    Accessible.name: i18nc("@title:group accessible", "Destinations")

    // Athena's facets, in the desktop's accent color.
    Shape {
        id: facets
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.min(Kirigami.Units.gridUnit * 10, root.height * 0.24)
        opacity: root.unfolded
        visible: opacity > 0 && root.height > column.implicitHeight + height * 0.6
        preferredRendererType: Shape.CurveRenderer
        component Facet: ShapePath {
            property real strength: 0.1
            strokeWidth: -1
            fillColor: Qt.alpha(Kirigami.Theme.highlightColor, strength)
        }
        Facet {
            strength: 0.10
            PathPolyline { path: [Qt.point(0, facets.height * 0.1), Qt.point(facets.width * 0.55, facets.height * 0.62), Qt.point(0, facets.height), Qt.point(0, facets.height * 0.1)] }
        }
        Facet {
            strength: 0.24
            PathPolyline { path: [Qt.point(0, facets.height * 0.45), Qt.point(facets.width * 0.55, facets.height * 0.62), Qt.point(facets.width * 0.3, facets.height), Qt.point(0, facets.height), Qt.point(0, facets.height * 0.45)] }
        }
        Facet {
            strength: 0.16
            PathPolyline { path: [Qt.point(facets.width * 0.55, facets.height * 0.62), Qt.point(facets.width, facets.height * 0.3), Qt.point(facets.width, facets.height), Qt.point(facets.width * 0.3, facets.height), Qt.point(facets.width * 0.55, facets.height * 0.62)] }
        }
        Facet {
            strength: 0.2
            PathPolyline { path: [Qt.point(facets.width * 0.72, facets.height), Qt.point(facets.width, facets.height * 0.55), Qt.point(facets.width, facets.height), Qt.point(facets.width * 0.72, facets.height)] }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        ScrollArea {
            id: scroll
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
            Layout.fillWidth: true
            Layout.fillHeight: true

            Item {
                width: scroll.availableWidth
                implicitHeight: column.implicitHeight

                // Behind the open page's row. It glides from the last one.
                Rectangle {
                    id: marker
                    property Item row: null
                    property real start: 0
                    property real travel: 1
                    readonly property real goal: row ? row.parent.y + row.y : 0
                    function moveTo(item: Item) {
                        const first = row === null;
                        const from = y;
                        glide.stop();
                        start = from;
                        travel = first ? 1 : 0;
                        row = item;
                        if (!first) {
                            glide.start();
                        }
                    }
                    visible: row !== null && row.visible
                    x: Style.sidebarMargin
                    y: start + (goal - start) * travel
                    width: parent.width - x * 2
                    height: row?.height ?? 0
                    radius: Style.radius
                    color: Kirigami.Theme.highlightColor
                    NumberAnimation { id: glide; target: marker; property: "travel"; from: 0; to: 1; duration: Style.slow; easing.type: Easing.OutQuint }
                }
                ColumnLayout {
                    id: column
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: root.model
                        ColumnLayout {
                            id: group
                            required property var modelData
                            required property int index
                            visible: modelData.items.some(item => item.visible)
                            spacing: 1
                            Layout.fillWidth: true

                            Item {
                                implicitHeight: Kirigami.Units.largeSpacing + (heading.implicitHeight + Kirigami.Units.smallSpacing * 2) * root.unfolded
                                Layout.fillWidth: true
                                Rectangle {
                                    visible: group.index > 0
                                    anchors.centerIn: parent
                                    width: Kirigami.Units.gridUnit
                                    height: 1
                                    color: Style.mix(root.color, Kirigami.Theme.textColor, 0.2)
                                    opacity: 1 - root.unfolded
                                }
                                QQC2.Label {
                                    id: heading
                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.sidebarMargin + Kirigami.Units.largeSpacing; bottomMargin: Kirigami.Units.smallSpacing }
                                    visible: opacity > 0
                                    opacity: root.unfolded
                                    text: group.modelData.title
                                    color: Kirigami.Theme.disabledTextColor
                                    font: Style.smallStrong
                                    elide: Text.ElideRight
                                    Accessible.role: Accessible.Heading
                                }
                            }
                            Repeater {
                                model: group.modelData.items
                                QQC2.ItemDelegate {
                                    id: item
                                    required property var modelData
                                    readonly property int badge: root.badges[modelData.key] ?? 0
                                    readonly property color foreground: highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

                                    visible: modelData.visible
                                    text: modelData.text
                                    highlighted: root.current === modelData.key
                                    onHighlightedChanged: if (highlighted) marker.moveTo(item)
                                    Component.onCompleted: if (highlighted) marker.moveTo(item)
                                    Component.onDestruction: if (marker.row === item) marker.row = null
                                    leftInset: 0
                                    rightInset: 0
                                    topInset: 0
                                    bottomInset: 0
                                    topPadding: Kirigami.Units.largeSpacing
                                    bottomPadding: topPadding
                                    leftPadding: Kirigami.Units.largeSpacing
                                    rightPadding: Kirigami.Units.largeSpacing
                                    Layout.fillWidth: true
                                    Layout.leftMargin: Style.sidebarMargin
                                    Layout.rightMargin: Style.sidebarMargin
                                    Accessible.role: Accessible.PageTab
                                    Accessible.name: badge > 0 ? i18nc("accessible name: page, number", "%1, %2", text, badge) : text
                                    Accessible.selected: highlighted
                                    QQC2.ToolTip.text: text
                                    QQC2.ToolTip.visible: root.collapsed && hovered
                                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

                                    onClicked: modelData.trigger()
                                    Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
                                    Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
                                    Keys.onReturnPressed: click()

                                    background: Rectangle {
                                        radius: Style.radius
                                        color: Qt.alpha(Kirigami.Theme.textColor, item.highlighted ? 0 : item.down ? 0.16 : item.hovered ? 0.09 : 0)
                                        Behavior on color { ColorFade {} }
                                        FocusRing { shown: item.visualFocus; inset: 1; border.color: item.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.focusColor }
                                    }
                                    contentItem: Item {
                                        implicitHeight: Math.max(name.implicitHeight, Style.sidebarIcon)
                                        implicitWidth: Style.sidebarIcon
                                        RowLayout {
                                            anchors.fill: parent
                                            spacing: Kirigami.Units.largeSpacing * 1.25
                                            Kirigami.Icon {
                                                source: item.modelData.icon.name
                                                fallback: "package-x-generic-symbolic"
                                                isMask: true
                                                color: item.foreground
                                                opacity: item.highlighted || item.hovered ? 1 : 0.8
                                                Behavior on opacity { NumberAnimation { duration: Style.fast } }
                                                Layout.preferredWidth: Style.sidebarIcon
                                                Layout.minimumWidth: Style.sidebarIcon
                                                Layout.preferredHeight: Style.sidebarIcon
                                            }
                                            QQC2.Label {
                                                id: name
                                                visible: root.unfolded > 0
                                                opacity: root.unfolded
                                                text: item.text
                                                color: item.foreground
                                                font.weight: item.highlighted ? Font.DemiBold : Font.Normal
                                                Behavior on color { ColorFade {} }
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Rectangle {
                                                visible: item.badge > 0 && root.unfolded === 1
                                                radius: height / 2
                                                color: item.highlighted ? Qt.alpha(Kirigami.Theme.highlightedTextColor, 0.25) : Kirigami.Theme.highlightColor
                                                implicitHeight: count.implicitHeight + 2
                                                implicitWidth: Math.max(implicitHeight, count.implicitWidth + Kirigami.Units.largeSpacing)
                                                QQC2.Label {
                                                    id: count
                                                    anchors.centerIn: parent
                                                    text: item.badge
                                                    color: Kirigami.Theme.highlightedTextColor
                                                    font: Style.smallStrong
                                                }
                                            }
                                        }
                                    }
                                    Rectangle {
                                        visible: item.badge > 0 && root.unfolded < 1
                                        anchors { right: parent.right; top: parent.top; margins: 3 }
                                        width: Kirigami.Units.smallSpacing * 2
                                        height: width
                                        radius: width / 2
                                        color: item.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.highlightColor
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        ToolbarButton {
            text: root.collapsed ? i18nc("@action:button", "Expand sidebar") : i18nc("@action:button", "Collapse sidebar")
            icon.name: root.collapsed ? "sidebar-expand-left" : "sidebar-collapse-left"
            onClicked: root.collapseRequested(!root.collapsed)
            Layout.alignment: root.collapsed ? Qt.AlignHCenter : Qt.AlignRight
            Layout.margins: Kirigami.Units.smallSpacing
        }
    }
}
