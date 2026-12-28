import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Packages in rows and sortable columns, with checkboxes.
//
// Columns: {key, title, width (grid units), minimum (hide when the table is
// narrower, in grid units), display (the role shown, when it isn't the one
// sorted by), stretch (its share of the space left, instead of a
// width)}. The first column stretches too.
Pane {
    id: root

    required property RecordFilter filter
    property var columns: []
    property bool checkable: true
    property alias currentIndex: list.currentIndex
    readonly property var currentRecord: list.currentIndex >= 0 && list.currentIndex < filter.count ? filter.get(list.currentIndex) : null
    readonly property RecordModel records: filter.sourceModel as RecordModel
    readonly property real units: width / Kirigami.Units.gridUnit
    readonly property var visibleColumns: columns.filter((column, index) => index === 0 || !column.minimum || units >= column.minimum)

    signal activated(var record)

    function columnWidth(index: int, column: var): real {
        return stretch(index, column) > 0 ? 1 : column.width * Kirigami.Units.gridUnit;
    }

    function stretch(index: int, column: var): int {
        return column.stretch ?? (index === 0 ? 2 : -1);
    }

    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 1
        spacing: 0

        Rectangle {
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Button
            color: Kirigami.Theme.backgroundColor
            implicitHeight: header.implicitHeight
            topLeftRadius: root.radius - 1
            topRightRadius: root.radius - 1
            Layout.fillWidth: true

            RowLayout {
                id: header
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.largeSpacing * 1.5
                anchors.rightMargin: Kirigami.Units.largeSpacing + list.QQC2.ScrollBar.vertical.width
                spacing: Kirigami.Units.largeSpacing

                CheckItem {
                    visible: root.checkable
                    enabled: root.filter.count > 0
                    checked: root.filter.allChecked
                    Accessible.name: i18nc("@option:check", "Select all")
                    onToggled: {
                        root.filter.checkAll(checked);
                        checked = Qt.binding(() => root.filter.allChecked);
                    }
                }
                Repeater {
                    model: root.visibleColumns
                    QQC2.AbstractButton {
                        id: heading
                        required property var modelData
                        required property int index
                        readonly property bool sorted: root.filter.sortKey === modelData.key
                        text: modelData.title
                        implicitHeight: Style.control
                        Accessible.role: Accessible.ColumnHeader
                        Accessible.description: !sorted ? "" : root.filter.descending ? i18n("Sorted, descending") : i18n("Sorted, ascending")
                        onClicked: root.filter.sortBy(modelData.key)
                        Layout.fillWidth: root.stretch(index, modelData) > 0
                        Layout.horizontalStretchFactor: root.stretch(index, modelData)
                        Layout.preferredWidth: root.columnWidth(index, modelData)
                        contentItem: RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            QQC2.Label {
                                text: heading.text
                                font.weight: Font.DemiBold
                                color: heading.hovered || heading.visualFocus ? Kirigami.Theme.hoverColor : Kirigami.Theme.textColor
                                elide: Text.ElideRight
                                Layout.fillWidth: !heading.sorted
                            }
                            Kirigami.Icon {
                                visible: heading.sorted
                                source: root.filter.descending ? "arrow-down-symbolic" : "arrow-up-symbolic"
                                implicitWidth: Kirigami.Units.iconSizes.small * 0.75
                                implicitHeight: implicitWidth
                            }
                            Item { visible: heading.sorted; Layout.fillWidth: true }
                        }
                    }
                }
            }
            Kirigami.Separator {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            }
        }

        ListView {
            id: list
            model: root.filter
            clip: true
            focus: true
            activeFocusOnTab: true
            keyNavigationEnabled: true
            reuseItems: true
            currentIndex: -1
            highlightMoveDuration: 0
            highlightResizeDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            Layout.fillWidth: true
            Layout.fillHeight: true
            Accessible.role: Accessible.Table

            QQC2.ScrollBar.vertical: SlimBar {}
            Kirigami.WheelHandler { target: list }

            Keys.onReturnPressed: if (currentIndex >= 0) root.activated(root.filter.get(currentIndex))
            Keys.onEnterPressed: if (currentIndex >= 0) root.activated(root.filter.get(currentIndex))
            Keys.onSpacePressed: if (currentIndex >= 0 && root.checkable) root.records.setChecked(root.currentRecord.key, !currentItem.checked)
            Keys.onMenuPressed: if (currentIndex >= 0) menu.show(root.filter.get(currentIndex))
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                    currentIndex = event.key === Qt.Key_Home ? 0 : count - 1;
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                    const page = Math.floor(height / Style.rowHeight) * (event.key === Qt.Key_PageUp ? -1 : 1);
                    currentIndex = Math.max(0, Math.min(count - 1, currentIndex + page));
                    event.accepted = true;
                } else if (event.matches(StandardKey.SelectAll) && root.checkable) {
                    root.filter.checkAll(true);
                    event.accepted = true;
                }
            }

            delegate: Item {
                id: row
                required property var model
                required property int index
                readonly property bool current: ListView.isCurrentItem
                readonly property bool checked: model.checked ?? false
                readonly property color foreground: current ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

                width: ListView.view.width
                height: Style.rowHeight
                Accessible.role: Accessible.Row
                Accessible.name: model.title ?? ""
                Accessible.selected: current
                Accessible.checkable: root.checkable
                Accessible.checked: checked

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    radius: Style.radiusSmall
                    color: row.index % 2 ? Kirigami.Theme.alternateBackgroundColor : "transparent"
                }
                // Apart from the stripes, which mustn't fade as rows are reused.
                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    radius: Style.radiusSmall
                    color: row.current ? Kirigami.Theme.highlightColor
                        : row.checked ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                        : Qt.alpha(Kirigami.Theme.textColor, hover.hovered ? 0.08 : 0)
                    Behavior on color { ColorFade {} }
                    opacity: row.current && !list.activeFocus ? 0.85 : 1
                }
                HoverHandler { id: hover }
                TapHandler {
                    onTapped: {
                        list.currentIndex = row.index;
                        list.forceActiveFocus(Qt.MouseFocusReason);
                    }
                    onDoubleTapped: root.activated(root.filter.get(row.index))
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        list.currentIndex = row.index;
                        menu.show(root.filter.get(row.index));
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.largeSpacing * 1.5
                    anchors.rightMargin: Kirigami.Units.largeSpacing + list.QQC2.ScrollBar.vertical.width
                    spacing: Kirigami.Units.largeSpacing

                    CheckItem {
                        visible: root.checkable
                        checked: row.checked
                        focusPolicy: Qt.NoFocus
                        Accessible.name: i18nc("@option:check", "Select %1", row.model.title)
                        onToggled: {
                            const wanted = checked;
                            checked = Qt.binding(() => row.checked);
                            root.records.setChecked(row.model.key, wanted);
                        }
                    }
                    Repeater {
                        model: root.visibleColumns
                        RowLayout {
                            id: cell
                            required property var modelData
                            required property int index
                            spacing: Kirigami.Units.largeSpacing
                            Layout.fillWidth: root.stretch(index, modelData) > 0
                            Layout.horizontalStretchFactor: root.stretch(index, modelData)
                            Layout.preferredWidth: root.columnWidth(index, modelData)
                            AppIcon {
                                visible: cell.index === 0
                                source: cell.index === 0 ? row.model.icon ?? "" : ""
                                name: cell.index === 0 ? row.model.name ?? "" : ""
                                size: Style.rowIcon
                            }
                            QQC2.Label {
                                text: {
                                    const key = cell.modelData.display ?? cell.modelData.key;
                                    return key === "source" ? Store.sourceLabel(row.model.source) : String(row.model[key] ?? "");
                                }
                                textFormat: Text.PlainText
                                color: row.foreground
                                opacity: cell.index === 0 || row.current ? 1 : 0.8
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }
    }
    PackageMenu {
        id: menu
        model: root.checkable ? root.records : null
    }
}
