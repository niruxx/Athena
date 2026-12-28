import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Every page: a title row with actions, then the content.
FocusScope {
    id: root

    property string title
    property string subtitle
    property string iconName
    // Shown in the status bar while this page is open.
    property string status
    property bool headerVisible: true
    property bool canGoBack: false
    // The title row lines up with content that's narrower than the page.
    property real maximumContentWidth: Number.POSITIVE_INFINITY
    // Too narrow for every label.
    readonly property bool narrow: width < Kirigami.Units.gridUnit * 46
    property alias actions: actionRow.data
    default property alias content: body.data

    // Ctrl+F and Ctrl+R.
    function find() {
        Nav.open("search");
    }
    function reload() {
        Store.reload();
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Style.pageMargin
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            visible: root.headerVisible
            spacing: Kirigami.Units.largeSpacing
            Layout.fillWidth: true
            Layout.maximumWidth: root.maximumContentWidth
            Layout.alignment: Qt.AlignHCenter

            ToolbarButton {
                visible: root.canGoBack
                text: i18nc("@action:button", "Back")
                icon.name: "go-previous"
                onClicked: Nav.backRequested()
            }
            Kirigami.Icon {
                visible: root.iconName !== ""
                source: root.iconName + "-symbolic"
                fallback: root.iconName
                isMask: true
                color: Kirigami.Theme.textColor
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
            }
            ColumnLayout {
                spacing: 0
                Kirigami.Heading {
                    text: root.title
                    level: 1
                    font.weight: Font.Bold
                    font.letterSpacing: -0.2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                QQC2.Label {
                    visible: text !== ""
                    text: root.subtitle
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
            RowLayout {
                id: actionRow
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: false
            }
        }
    }
}
