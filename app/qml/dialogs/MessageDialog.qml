import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    id: root

    property string text

    closeButton: true
    contentItem: QQC2.ScrollView {
        contentWidth: availableWidth
        Kirigami.SelectableLabel {
            text: root.text
            // The dialog is as tall as this text, so its width must not depend on
            // whether the scroll bar shows.
            width: root.availableWidth - Kirigami.Units.gridUnit
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
}
