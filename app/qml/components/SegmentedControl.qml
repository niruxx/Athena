import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A few mutually exclusive choices side by side.
Pane {
    id: root

    // [{key, label}]
    property var options: []
    property string current: ""
    signal chosen(string key)
    readonly property Item active: tabs.count > 0 ? tabs.itemAt(options.findIndex(option => option.key === current)) : null

    implicitWidth: row.implicitWidth + 6
    implicitHeight: Math.max(Style.control, row.implicitHeight + 6)
    radius: Style.radius
    Kirigami.Theme.colorSet: Kirigami.Theme.Button

    // Glides to the choice.
    Rectangle {
        visible: root.active !== null
        x: row.x + (root.active?.x ?? 0)
        y: row.y
        width: root.active?.width ?? 0
        height: row.height
        radius: Style.radiusSmall
        color: Kirigami.Theme.highlightColor
        Behavior on x { enabled: root.visible; NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: root.visible; NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
    }
    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2
        Repeater {
            id: tabs
            model: root.options
            QQC2.AbstractButton {
                id: option
                required property var modelData
                required property int index
                text: modelData.label
                checkable: true
                autoExclusive: true
                checked: root.current === modelData.key
                horizontalPadding: Kirigami.Units.largeSpacing * 1.25
                verticalPadding: Kirigami.Units.smallSpacing
                focusPolicy: Qt.StrongFocus
                Accessible.role: Accessible.RadioButton
                onClicked: {
                    checked = Qt.binding(() => root.current === modelData.key);
                    root.chosen(modelData.key);
                }
                Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
                Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
                contentItem: QQC2.Label {
                    text: option.text
                    color: option.checked ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    font.weight: Font.Medium
                    Behavior on color { ColorFade {} }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Style.radiusSmall
                    color: Qt.alpha(Kirigami.Theme.textColor, option.hovered && !option.checked ? 0.09 : 0)
                    Behavior on color { ColorFade {} }
                    FocusRing { shown: option.visualFocus; inset: -1; radius: Style.radiusSmall + 1 }
                }
                Layout.fillHeight: true
            }
        }
    }
}
