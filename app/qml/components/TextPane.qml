import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Fixed-width text in a scrolling frame: logs, plans, build files.
ScrollArea {
    id: root

    property alias text: area.text
    property alias readOnly: area.readOnly
    property alias area: area
    property bool wrap: true
    // What the text is, for screen readers.
    required property string label

    QQC2.TextArea {
        id: area
        Accessible.name: root.label
        readOnly: true
        padding: Kirigami.Units.largeSpacing
        background: FieldFrame { active: area.activeFocus }
        textFormat: TextEdit.PlainText
        font: Store.fixedFont()
        wrapMode: root.wrap ? TextEdit.WrapAtWordBoundaryOrAnywhere : TextEdit.NoWrap
        // Tab moves on instead of being trapped.
        Keys.onTabPressed: event => {
            event.accepted = readOnly;
            if (readOnly) {
                nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason);
            }
        }
    }
}
