import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// One application, large, with a screenshot fading in from the right.
Pane {
    id: root

    property var app: null
    readonly property var offer: app ? Nav.offer(app) : null
    readonly property string screenshot: details.value?.screenshots?.[0] ?? ""

    implicitHeight: Math.max(Kirigami.Units.gridUnit * 13, content.implicitHeight + Kirigami.Units.gridUnit * 2)
    clip: true

    onOfferChanged: if (offer && details.value?.name !== offer.name) {
        details.load("details", {source: offer.source, name: offer.name, repository: offer.repository, installRef: offer.installRef});
    }
    Request { id: details }

    // A hint of the application's own color.
    Kirigami.ImageColors {
        id: colors
        source: icon
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: root.radius - 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.1; color: "transparent" }
            GradientStop { position: 0.6; color: Qt.alpha(colors.highlight, 0.35) }
        }
    }
    Item {
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right; margins: 1 }
        width: parent.width * 0.6
        visible: root.width > Kirigami.Units.gridUnit * 36

        Image {
            id: shot
            anchors.fill: parent
            source: root.screenshot ? "image://athena/screenshot/" + encodeURIComponent(root.screenshot) : ""
            sourceSize.width: Kirigami.Units.gridUnit * 60 * Screen.devicePixelRatio
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            verticalAlignment: Image.AlignTop
            opacity: status === Image.Ready ? 1 : 0
            Accessible.ignored: true
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Kirigami.ColorUtils.tintWithAlpha(root.color, colors.highlight, 0.28) }
                GradientStop { position: 0.4; color: Qt.alpha(root.color, 0.2) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
    }

    // The screenshot reaches into the frame's corners.
    Corners {
        anchors.fill: parent
        radius: root.radius
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: 1
        border.color: root.border.color
    }

    RowLayout {
        id: content
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.gridUnit }
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 32)
        spacing: Kirigami.Units.gridUnit * 1.5

        AppIcon {
            id: icon
            source: root.app?.icon ?? ""
            name: root.app?.name ?? ""
            size: Kirigami.Units.iconSizes.enormous * 0.9
        }
        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing
            QQC2.Label {
                text: i18nc("@title above the application of the day", "Featured")
                color: Kirigami.Theme.disabledTextColor
                font: Kirigami.Theme.smallFont
            }
            Kirigami.Heading {
                text: root.app?.title ?? ""
                level: 1
                font.weight: Font.Bold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            QQC2.Label {
                text: root.app?.summary ?? ""
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 18
            }
            RowLayout {
                spacing: Kirigami.Units.largeSpacing
                AccentButton {
                    text: i18nc("@action:button", "View Details")
                    icon.name: "go-next"
                    LayoutMirroring.enabled: true
                    onClicked: Nav.details(root.app)
                }
                InstallButton { record: root.app ?? ({}); filled: false }
            }
        }
    }
}
