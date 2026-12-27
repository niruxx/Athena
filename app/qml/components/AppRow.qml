import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// An application in a list.
QQC2.ItemDelegate {
    id: root

    required property var app
    property bool showDate: false
    readonly property var offers: app.offers ?? []
    readonly property bool roomy: width > Kirigami.Units.gridUnit * 40

    text: app.title ?? ""
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: Kirigami.Units.smallSpacing
    Accessible.name: text
    Accessible.description: app.summary ?? ""
    onClicked: Nav.details(app)
    Keys.onReturnPressed: click()

    background: Rectangle {
        color: root.hovered || root.visualFocus ? Qt.alpha(Kirigami.Theme.hoverColor, root.down ? 0.3 : 0.12) : Qt.alpha(Kirigami.Theme.hoverColor, 0)
        Behavior on color { ColorFade {} }
        Kirigami.Separator {
            visible: root.y > 0
            anchors { left: parent.left; right: parent.right; top: parent.top }
        }
    }
    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing
        AppIcon {
            source: root.app.icon ?? ""
            name: root.app.name ?? ""
            size: Settings.compactRows ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.medium
        }
        GridLayout {
            // The summary goes beside the name when there's room.
            columns: root.roomy ? 2 : 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: 0
            Layout.fillWidth: true
            QQC2.Label {
                text: root.text
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: !root.roomy
                Layout.preferredWidth: root.roomy ? Kirigami.Units.gridUnit * 13 : -1
            }
            QQC2.Label {
                visible: root.roomy || !Settings.compactRows
                text: root.app.summary ?? ""
                textFormat: Text.PlainText
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
        QQC2.Label {
            visible: root.roomy
            text: root.showDate ? Store.formatDate(root.app.released ?? 0) : root.app.size ?? ""
            color: Kirigami.Theme.disabledTextColor
            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
        }
        SourceLabel {
            visible: root.roomy
            sourceKey: root.offers[0]?.sourceKey ?? ""
            label: [...new Set(Array.from(root.offers).map(offer => Store.sourceLabel(offer.source)))].join(", ")
            Layout.fillWidth: false
            Layout.preferredWidth: Kirigami.Units.gridUnit * 8
        }
        InstallButton {
            record: root.app
            Layout.preferredWidth: Kirigami.Units.gridUnit * 5.5
        }
    }
}
