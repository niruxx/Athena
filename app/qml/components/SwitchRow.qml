import QtQuick
import QtQuick.Controls as QQC2
import io.github.niruxx.athena

// A SectionRow with a switch. `active` is the stored state: bind it, and
// change what it's bound to in onRequested.
SectionRow {
    id: root

    property bool active: false
    signal requested(bool active)

    onClicked: requested(!active)
    focusPolicy: Qt.NoFocus

    ToggleSwitch {
        id: toggle
        checked: root.active
        Accessible.name: root.title
        Accessible.description: root.subtitle
        onToggled: {
            const wanted = checked;
            // Shows the stored state again until it really changes.
            checked = Qt.binding(() => root.active);
            root.requested(wanted);
        }
    }
}
