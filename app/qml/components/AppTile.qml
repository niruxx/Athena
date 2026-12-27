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

    padding: Kirigami.Units.largeSpacing
    implicitHeight: Kirigami.Units.gridUnit * 6.4
    text: app.title ?? ""
    Accessible.name: text
    Accessible.description: app.summary ?? ""
    onClicked: Nav.details(app)
    // Gives a little under the pointer.
    scale: down ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
    Keys.onReturnPressed: click()

    background: Pane {
        color: root.hovered || root.visualFocus ? Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.hoverColor, 0.1) : Kirigami.Theme.backgroundColor
        Behavior on color { ColorFade {} }
        border.width: root.framed || root.visualFocus ? 1 : 0
        anchors.fill: parent
        anchors.leftMargin: root.framed ? 0 : 1
    }
    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Layout.fillWidth: true
            Layout.fillHeight: true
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
