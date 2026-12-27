import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The packages a transaction changes, grouped by what happens to them.
Pane {
    id: root

    // As Transactions.changes has them.
    property var changes: []
    // It already happened.
    property bool done: false

    readonly property var headings: ({
        needed: i18n("Needed by"),
        remove: done ? i18n("Removed") : i18n("To remove"),
        install: done ? i18n("Installed") : i18n("To install"),
        update: done ? i18n("Updated") : i18n("To update"),
        downgrade: done ? i18n("Downgraded") : i18n("To downgrade"),
        reinstall: done ? i18n("Reinstalled") : i18n("To reinstall")
    })
    // Headings and packages in one list. What was asked for comes first.
    readonly property var rows: {
        const all = Array.from(changes);
        const result = [];
        for (const action of Object.keys(headings)) {
            const group = all.filter(change => change.action === action);
            if (group.length > 0) {
                result.push({heading: headings[action], count: group.length});
                result.push(...group.filter(change => !change.extra), ...group.filter(change => change.extra));
            }
        }
        return result;
    }

    implicitHeight: Math.min(list.contentHeight + Kirigami.Units.smallSpacing * 2, Kirigami.Units.gridUnit * 18)

    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        clip: true
        model: root.rows
        boundsBehavior: Flickable.StopAtBounds
        activeFocusOnTab: contentHeight > height
        Keys.onUpPressed: bar.decrease()
        Keys.onDownPressed: bar.increase()
        Accessible.role: Accessible.List
        Accessible.name: i18n("What will change")
        QQC2.ScrollBar.vertical: QQC2.ScrollBar { id: bar }

        delegate: RowLayout {
            id: row
            required property var modelData
            readonly property bool heading: modelData.heading !== undefined

            width: ListView.view.width - (bar.visible ? bar.width : 0)
            height: Kirigami.Units.gridUnit * 1.6
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                text: row.heading ? row.modelData.heading : (row.modelData.title || row.modelData.name)
                textFormat: Text.PlainText
                font.weight: row.heading ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
                Layout.leftMargin: row.heading ? Kirigami.Units.smallSpacing : Kirigami.Units.largeSpacing * 2
                Layout.maximumWidth: row.width * 0.6
            }
            QQC2.Label {
                visible: row.modelData.extra === true
                text: i18nc("a package that changes along with the ones chosen", "dependency")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
            QQC2.Label {
                text: row.heading ? row.modelData.count : row.modelData.version
                textFormat: Text.PlainText
                color: Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideMiddle
                Layout.fillWidth: true
                Layout.rightMargin: Kirigami.Units.smallSpacing
            }
        }
    }
}
