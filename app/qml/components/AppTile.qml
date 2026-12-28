import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// An application in a grid.
QQC2.ItemDelegate {
    id: root

    required property var app
    property bool framed: true
    readonly property var offers: app.offers ?? []
    // "Flatpak", or "pacman + 1"
    readonly property string sources: {
        const labels = [...new Set(Array.from(offers).map(offer => Store.sourceLabel(offer.source)))];
        return labels.join(", ");
    }

    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    padding: Style.tilePadding
    // The desktop style sets its own.
    topPadding: padding
    bottomPadding: padding
    implicitHeight: Style.tileHeight
    text: app.title ?? ""
    Accessible.name: text
    Accessible.description: app.summary ?? ""
    onClicked: Nav.details(app)
    // Gives a little under the pointer.
    scale: down ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
    Keys.onReturnPressed: click()

    background: Pane {
        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, root.down ? 0.12 : root.hovered || root.visualFocus ? 0.06 : 0)
        Behavior on color { ColorFade {} }
        radius: root.framed ? Style.radiusLarge : Style.radius
        border.width: root.visualFocus || root.highlighted ? 2 : root.framed ? 1 : 0
        border.color: root.visualFocus || root.highlighted ? Kirigami.Theme.focusColor
            : Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, root.hovered ? 0.3 : 0.14)
        Behavior on border.color { ColorFade {} }
        anchors.fill: parent
        anchors.leftMargin: root.framed ? 0 : Kirigami.Units.smallSpacing
        anchors.rightMargin: anchors.leftMargin
    }
    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Layout.fillWidth: true
            // Takes what the button leaves, so buttons line up between tiles
            // whatever the length of the summary.
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            Layout.preferredHeight: 0
            Layout.maximumHeight: root.height
            AppIcon {
                source: root.app.icon ?? ""
                name: root.app.name ?? ""
                size: Kirigami.Units.iconSizes.large
                Layout.alignment: Qt.AlignTop
            }
            ColumnLayout {
                spacing: 0
                Layout.alignment: Qt.AlignTop
                QQC2.Label {
                    text: root.text
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                QQC2.Label {
                    text: root.app.summary ?? ""
                    textFormat: Text.PlainText
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            SourceLabel {
                sourceKey: root.offers[0]?.sourceKey ?? ""
                label: [root.sources, root.app.size].filter(Boolean).join(" · ")
                Layout.fillWidth: true
            }
            InstallButton { record: root.app }
        }
    }
}
