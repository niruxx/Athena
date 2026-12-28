import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppPage {
    id: root

    readonly property var entries: Array.from(timeline.value ?? []).filter(entry =>
        (sources.source < 0 || entry.source === Store.sources[sources.source].key) && entry.event.toLowerCase().includes(search.text.trim().toLowerCase()))

    title: i18nc("@title", "History")
    iconName: "view-history"
    subtitle: i18n("What your package managers recorded")

    function find() { search.forceActiveFocus(); }
    function reload() {
        timeline.load("timeline", {});
        if (raw.checked) {
            loadRaw();
        }
    }
    function loadRaw() {
        log.load("history", {source: Math.max(0, sources.source)});
    }
    Component.onCompleted: reload()
    Connections {
        target: Store
        function onPackagesChanged() { root.reload(); }
    }
    Request { id: timeline }
    Request { id: log }

    actions: ToolbarButton {
        text: i18nc("@action:button", "Reload")
        icon.name: "view-refresh"
        onClicked: root.reload()
    }
    RowLayout {
        Layout.fillWidth: true
        SearchBox {
            id: search
            enabled: !raw.checked
            focusSequence: ""
            placeholderText: i18n("Filter history…")
            Layout.fillWidth: true
        }
        SourceCombo {
            id: sources
            // The AUR's history is in pacman's log.
            except: ["aur"]
            onChosen: chosen => {
                source = chosen;
                if (raw.checked) {
                    root.loadRaw();
                }
            }
        }
        CheckItem {
            id: raw
            text: i18nc("@option:check", "Original log")
            onToggled: if (checked) root.loadRaw()
        }
    }
    Pane {
        visible: !raw.checked && root.entries.length > 0
        clip: true
        Layout.fillWidth: true
        Layout.fillHeight: true
        ListView {
            anchors.fill: parent
            anchors.margins: 1
            model: root.entries
            clip: true
            focus: true
            activeFocusOnTab: true
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: SlimBar {}
            delegate: QQC2.ItemDelegate {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width - ListView.view.QQC2.ScrollBar.vertical.width
                height: Style.rowHeight
                text: modelData.event
                readonly property string sourceName: Array.from(Store.sources).find(source => source.key === modelData.source)?.label ?? modelData.source
                readonly property string when: Store.formatDateTime(modelData.timestamp ?? 0) || modelData.date
                Accessible.name: [when, sourceName, text].join(", ")
                QQC2.ToolTip.text: modelData.summary
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                leftInset: 0
                rightInset: 0
                topInset: 0
                bottomInset: 0
                leftPadding: Kirigami.Units.largeSpacing * 1.5
                background: RowFace { fill: row.hovered || row.visualFocus ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : row.index % 2 ? Kirigami.Theme.alternateBackgroundColor : Qt.alpha(Kirigami.Theme.alternateBackgroundColor, 0) }
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    QQC2.Label { text: row.when; color: Kirigami.Theme.disabledTextColor; elide: Text.ElideRight; Layout.preferredWidth: Kirigami.Units.gridUnit * 9 }
                    QQC2.Label { text: row.sourceName; color: Kirigami.Theme.disabledTextColor; Layout.preferredWidth: Kirigami.Units.gridUnit * 4 }
                    QQC2.Label { text: row.text; textFormat: Text.PlainText; elide: Text.ElideRight; Layout.fillWidth: true }
                }
            }
        }
    }
    TextPane {
        label: i18n("Log")
        visible: raw.checked && !log.loading
        text: log.error || log.value || i18n("Nothing recorded.")
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    LoadingState {
        visible: raw.checked ? log.loading : timeline.loading && !timeline.loaded
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: !raw.checked && root.entries.length === 0 && timeline.loaded
        iconName: "view-history"
        text: timeline.error || (search.text === "" ? i18n("No history reported") : i18n("No matches"))
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
