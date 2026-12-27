import QtQuick
import QtQuick.Controls as QQC2
import io.github.niruxx.athena

// "All sources" and each package source. -1 is all of them.
QQC2.ComboBox {
    id: root

    property int source: -1
    // Keys to leave out, such as ["snap"].
    property var except: []
    signal chosen(int source)

    textRole: "label"
    valueRole: "source"
    model: [{label: i18nc("@item:inlistbox", "All sources"), source: -1}].concat(Array.from(Store.sources).filter(s => !except.includes(s.key)))
    currentIndex: Math.max(0, model.findIndex(entry => entry.source === source))
    Accessible.name: i18nc("@label", "Source")
    onActivated: root.chosen(currentValue)
}
