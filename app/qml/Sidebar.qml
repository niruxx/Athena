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
    signal collapseRequested(bool collapse)

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    color: Kirigami.Theme.backgroundColor
    clip: true
    Accessible.role: Accessible.PageTabList
    Accessible.name: i18nc("@title:group accessible", "Destinations")

    // Athena's facets, in the desktop's accent color.
    Shape {
        id: facets
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.min(Kirigami.Units.gridUnit * 10, root.height * 0.24)
        visible: !root.collapsed && root.height > column.implicitHeight + height * 0.6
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

        QQC2.ScrollView {
            id: scroll
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                id: column
                width: scroll.availableWidth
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

                        Kirigami.Separator {
                            visible: group.index > 0
                            opacity: 0.6
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.largeSpacing
                        }
                        QQC2.Label {
                            visible: !root.collapsed
                            text: group.modelData.title
                            color: Kirigami.Theme.disabledTextColor
                            font: Kirigami.Theme.smallFont
                            elide: Text.ElideRight
                            Accessible.role: Accessible.Heading
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.largeSpacing
                            Layout.bottomMargin: Kirigami.Units.smallSpacing
                            Layout.leftMargin: Kirigami.Units.largeSpacing * 2
                        }
                        Item {
                            visible: root.collapsed
                            implicitHeight: Kirigami.Units.largeSpacing
                        }
                        Repeater {
                            model: group.modelData.items
                            QQC2.ItemDelegate {
                                id: item
                                required property var modelData
                                readonly property int badge: root.badges[modelData.key] ?? 0

                                visible: modelData.visible
                                text: modelData.text
                                highlighted: root.current === modelData.key
                                topPadding: Kirigami.Units.smallSpacing * 1.5
                                bottomPadding: topPadding
                                leftPadding: root.collapsed ? 0 : Kirigami.Units.largeSpacing
                                rightPadding: root.collapsed ? 0 : Kirigami.Units.largeSpacing
                                Layout.fillWidth: true
                                Layout.leftMargin: Kirigami.Units.smallSpacing * (root.collapsed ? 1 : 2)
                                Layout.rightMargin: Layout.leftMargin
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
                                    color: item.highlighted ? Kirigami.Theme.highlightColor
                                        : item.hovered ? Qt.alpha(Kirigami.Theme.hoverColor, item.down ? 0.3 : 0.15) : Qt.alpha(Kirigami.Theme.hoverColor, 0)
                                    Behavior on color { ColorFade {} }
                                    border.width: item.visualFocus ? 1 : 0
                                    border.color: item.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.focusColor
                                }
                                contentItem: RowLayout {
                                    spacing: Kirigami.Units.largeSpacing
                                    Kirigami.Icon {
                                        source: item.modelData.icon.name
                                        fallback: "package-x-generic-symbolic"
                                        isMask: true
                                        color: item.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                        implicitWidth: Kirigami.Units.iconSizes.smallMedium * 0.9
                                        implicitHeight: implicitWidth
                                        Layout.alignment: Qt.AlignCenter
                                    }
                                    QQC2.Label {
                                        visible: !root.collapsed
                                        text: item.text
                                        color: item.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                        Behavior on color { ColorFade {} }
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Rectangle {
                                        visible: item.badge > 0 && !root.collapsed
                                        radius: height / 2
                                        color: item.highlighted ? Qt.alpha(Kirigami.Theme.highlightedTextColor, 0.25) : Kirigami.Theme.highlightColor
                                        implicitHeight: count.implicitHeight + 2
                                        implicitWidth: Math.max(implicitHeight, count.implicitWidth + Kirigami.Units.largeSpacing)
                                        QQC2.Label {
                                            id: count
                                            anchors.centerIn: parent
                                            text: item.badge
                                            color: Kirigami.Theme.highlightedTextColor
                                            font: Kirigami.Theme.smallFont
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: item.badge > 0 && root.collapsed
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
        ToolbarButton {
            text: root.collapsed ? i18nc("@action:button", "Expand sidebar") : i18nc("@action:button", "Collapse sidebar")
            icon.name: root.collapsed ? "sidebar-expand-left" : "sidebar-collapse-left"
            onClicked: root.collapseRequested(!root.collapsed)
            Layout.alignment: root.collapsed ? Qt.AlignHCenter : Qt.AlignRight
            Layout.margins: Kirigami.Units.smallSpacing
        }
    }
}
