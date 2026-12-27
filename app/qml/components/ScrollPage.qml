import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A page of sections that scrolls as a whole.
AppPage {
    id: root

    default property alias sections: column.data
    property bool loading: false

    maximumContentWidth: Style.readableWidth

    QQC2.ScrollView {
        id: scroll
        visible: !root.loading
        contentWidth: availableWidth
        Layout.fillWidth: true
        Layout.fillHeight: true

        Item {
            width: scroll.availableWidth
            implicitHeight: column.implicitHeight
            ColumnLayout {
                id: column
                // In the middle of the page, whether or not there's a scroll bar.
                x: Math.max(0, Math.min((scroll.width - width) / 2, parent.width - width))
                width: Math.min(parent.width, root.maximumContentWidth)
                spacing: Kirigami.Units.largeSpacing * 2
            }
        }
    }
    LoadingState {
        visible: root.loading
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
