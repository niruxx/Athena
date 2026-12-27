import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A dialog's buttons, at the end of its last row. Unlike DialogButtonBox, it
// keeps up when buttons come and go while the dialog is open.
Item {
    default property alias buttons: row.data

    implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: row.implicitHeight + Kirigami.Units.largeSpacing

    RowLayout {
        id: row
        spacing: Kirigami.Units.smallSpacing
        anchors {
            right: parent.right
            rightMargin: Kirigami.Units.largeSpacing
        }
    }
}
