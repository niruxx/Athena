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
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    leftPadding: Kirigami.Units.largeSpacing * 1.75
    rightPadding: Kirigami.Units.largeSpacing * 1.75
    topPadding: Kirigami.Units.largeSpacing
    bottomPadding: Kirigami.Units.largeSpacing
    Layout.fillWidth: true
    Accessible.name: title
    Accessible.description: subtitle

    background: RowFace {
        // Between rows, not above the first.
        separated: root.y > 0
        fill: Qt.alpha(Kirigami.Theme.textColor, !root.clickable ? 0 : root.down ? 0.15 : root.hovered || root.visualFocus ? 0.08 : 0)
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
                font.weight: Font.Medium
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
