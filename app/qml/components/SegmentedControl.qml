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

    implicitWidth: row.implicitWidth + 2
    implicitHeight: row.implicitHeight + 2
    Kirigami.Theme.colorSet: Kirigami.Theme.Button

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 1
        spacing: 0
        Repeater {
            model: root.options
            QQC2.AbstractButton {
                id: option
                required property var modelData
                required property int index
                text: modelData.label
                checkable: true
                autoExclusive: true
                checked: root.current === modelData.key
                horizontalPadding: Kirigami.Units.largeSpacing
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
                    Behavior on color { ColorFade {} }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Style.radius - 1
                    color: option.checked ? Kirigami.Theme.highlightColor : option.hovered ? Qt.alpha(Kirigami.Theme.hoverColor, 0.2) : Qt.alpha(Kirigami.Theme.hoverColor, 0)
                    Behavior on color { ColorFade {} }
                    border.width: option.visualFocus ? 1 : 0
                    border.color: Kirigami.Theme.focusColor
                }
                Layout.fillHeight: true
            }
        }
    }
}
