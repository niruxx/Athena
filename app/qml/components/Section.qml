import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A titled group of SectionRows in one frame.
ColumnLayout {
    id: root

    property string title
    property string description
    property alias actions: actionRow.data
    default property alias rows: list.data

    spacing: Kirigami.Units.smallSpacing * 1.5
    Layout.fillWidth: true

    RowLayout {
        visible: root.title !== "" || actionRow.children.length > 0
        Layout.fillWidth: true
        Kirigami.Heading {
            text: root.title
            level: 4
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        RowLayout {
            id: actionRow
            Layout.fillWidth: false
        }
    }
    QQC2.Label {
        visible: text !== ""
        text: root.description
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.Wrap
        Layout.fillWidth: true
        Layout.bottomMargin: Kirigami.Units.smallSpacing
    }
    Pane {
        // Not `visible`: rows inside something hidden count as hidden too.
        opacity: list.implicitHeight > 0 ? 1 : 0
        implicitHeight: list.implicitHeight > 0 ? list.implicitHeight + 2 : 0
        Layout.fillWidth: true
        ColumnLayout {
            id: list
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0
        }
    }
}
