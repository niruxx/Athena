import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A dialog's buttons, at the end of its last row. Unlike DialogButtonBox, it
// keeps up when buttons come and go while the dialog is open.
Item {
    default property alias buttons: row.data

    implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 3
    implicitHeight: row.implicitHeight + Kirigami.Units.largeSpacing * 3

    Rectangle {
        width: parent.width
        height: 1
        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.1)
    }

    RowLayout {
        id: row
        spacing: Kirigami.Units.largeSpacing
        anchors {
            right: parent.right
            rightMargin: Kirigami.Units.largeSpacing * 1.5
            verticalCenter: parent.verticalCenter
        }
    }
}
