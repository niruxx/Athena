import QtQuick
import QtQuick.Controls as QQC2
import io.github.niruxx.athena

// Picks a package group. `members` is {source, names} of the chosen one, or
// null for all groups.
QQC2.ComboBox {
    id: root

    property var members: null
    property var groups: []

    visible: groups.length > 0
    textRole: "label"
    model: [{label: i18n("All groups")}].concat(groups)
    Accessible.name: i18nc("@label", "Package group")
    onActivated: {
        members = null;
        if (currentIndex > 0) {
            const group = groups[currentIndex - 1];
            details.source = group.source;
            details.load("group", {source: group.source, id: group.id, meta: group.meta});
        } else {
            details.clear();
        }
    }

    Request {
        id: details
        property int source: -1
        onDone: group => root.members = {source: source, names: Array.from(group.packages).map(p => p.name)}
        onFailed: error => Store.toast(error)
    }
    Instantiator {
        model: Array.from(Store.sources).filter(source => source.native)
        delegate: Request {
            required property var modelData
            Component.onCompleted: load("groups", {source: modelData.source})
            onDone: found => {
                const all = root.groups.concat(Array.from(found).map(g => Object.assign({}, g, {label: g.installed ? i18nc("an installed group", "%1 ✓", g.name) : g.name})));
                all.sort((a, b) => b.installed - a.installed || a.name.localeCompare(b.name));
                root.groups = all;
            }
        }
    }
}
