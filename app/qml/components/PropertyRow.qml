import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A fact about a package. Hidden when the source didn't report it.
RowLayout {
    id: root

    property string label
    property string value
    property string link

    visible: value !== ""
    spacing: Kirigami.Units.largeSpacing
    Layout.fillWidth: true

    QQC2.Label {
        text: root.label
        color: Kirigami.Theme.disabledTextColor
        elide: Text.ElideRight
        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
        Layout.alignment: Qt.AlignTop
    }
    Kirigami.UrlButton {
        visible: root.link !== ""
        url: root.link
        text: root.value
        horizontalAlignment: Text.AlignLeft
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    Kirigami.SelectableLabel {
        visible: root.link === ""
        text: root.value
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        Accessible.name: root.label + ": " + root.value
        Layout.fillWidth: true
    }
}
