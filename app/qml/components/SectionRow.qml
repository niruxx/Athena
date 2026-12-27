import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// One line of a Section: icon, title, subtitle, and controls at the end.
QQC2.ItemDelegate {
    id: root

    property string title
    property string subtitle
    property string iconName
    // An image from the catalog, for applications.
    property string iconSource
    property int iconSize: Kirigami.Units.iconSizes.smallMedium
    property bool warning: false
    property bool subtitleSelectable: false
    // Opens something when clicked.
    property bool clickable: false
    default property alias controls: trailing.data

    text: title
    hoverEnabled: clickable
    focusPolicy: clickable ? Qt.StrongFocus : Qt.NoFocus
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    topPadding: Kirigami.Units.smallSpacing * 1.5
    bottomPadding: Kirigami.Units.smallSpacing * 1.5
    Layout.fillWidth: true
    Accessible.name: title
    Accessible.description: subtitle

    background: Rectangle {
        color: root.clickable && (root.hovered || root.visualFocus) ? Qt.alpha(Kirigami.Theme.hoverColor, root.down ? 0.3 : 0.14) : Qt.alpha(Kirigami.Theme.hoverColor, 0)
        Behavior on color { ColorFade {} }
        Kirigami.Separator {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            // Between rows, not above the first.
            visible: root.y > 0
        }
    }
    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        AppIcon {
            visible: root.iconName !== "" || root.iconSource !== ""
            source: root.iconSource
            name: root.iconName
            size: root.iconSize
        }
        ColumnLayout {
            spacing: 0
            QQC2.Label {
                text: root.title
                textFormat: Text.PlainText
                color: root.warning ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            QQC2.Label {
                visible: text !== ""
                text: root.subtitle
                textFormat: Text.PlainText
                color: Kirigami.Theme.disabledTextColor
                font: Kirigami.Theme.smallFont
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
        RowLayout {
            id: trailing
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: false
        }
        Kirigami.Icon {
            visible: root.clickable
            source: "go-next-symbolic"
            // Leans toward where it leads.
            transform: Translate {
                x: root.clickable && root.hovered ? Kirigami.Units.smallSpacing * (root.mirrored ? -1 : 1) : 0
                Behavior on x { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
            }
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
        }
    }
}
