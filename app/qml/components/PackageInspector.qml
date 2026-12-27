import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The selected package beside a table: its facts, and what changed.
Pane {
    id: root

    property var record: null
    // Shows the pending update's facts too.
    property bool update: false
    readonly property var info: details.value && record && details.value.name === record.name ? details.value : ({})
    default property alias actions: buttons.data

    function fact(key: string): string {
        return String((record && record[key]) || info[key] || "");
    }
    onRecordChanged: {
        delay.restart();
        if (record && record.key !== shownKey) {
            shownKey = record.key;
            appear.restart();
        }
    }
    property string shownKey
    Appear { id: appear; target: facts }
    Component.onCompleted: delay.restart()

    Request { id: details }
    Timer {
        id: delay
        // Not for every row passed with the arrow keys.
        interval: 180
        onTriggered: if (root.record) {
            details.load("details", {source: root.record.source, name: root.record.name, repository: root.record.repository, installRef: root.record.installRef, architecture: root.record.architecture});
        }
    }

    EmptyState {
        anchors.fill: parent
        visible: !root.record
        text: i18n("Nothing selected")
        explanation: i18n("Select a package to see its details.")
        iconName: "documentinfo"
    }
    ColumnLayout {
        id: facts
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        visible: root.record !== null
        spacing: Kirigami.Units.largeSpacing

        QQC2.ScrollView {
            id: scroll
            contentWidth: availableWidth
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                width: scroll.availableWidth
                spacing: Kirigami.Units.largeSpacing

                RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    AppIcon {
                        source: root.record?.icon ?? ""
                        name: root.record?.name ?? ""
                        size: Kirigami.Units.iconSizes.large
                    }
                    ColumnLayout {
                        spacing: 0
                        Kirigami.Heading {
                            text: root.record?.title ?? ""
                            level: 3
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            text: root.record?.name ?? ""
                            visible: text !== root.record?.title
                            color: Kirigami.Theme.disabledTextColor
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }
                }
                QQC2.Label {
                    text: root.record?.summary ?? ""
                    visible: text !== ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Kirigami.Separator { Layout.fillWidth: true }
                ColumnLayout {
                    spacing: Kirigami.Units.smallSpacing
                    PropertyRow { label: i18n("Installed"); value: root.fact("installedVersion") }
                    PropertyRow { label: i18n("New version"); value: root.update ? root.fact("availableVersion") : "" }
                    PropertyRow { label: i18n("Category"); value: root.fact("category") }
                    PropertyRow { label: i18n("License"); value: root.fact("licenses") }
                    PropertyRow { label: i18n("Source"); value: root.record ? Store.sourceLabel(root.record.source) : "" }
                    PropertyRow { label: i18n("Repository"); value: root.info.repository || root.fact("repository") }
                    PropertyRow { label: i18n("Architecture"); value: root.fact("architecture") }
                    PropertyRow { label: i18n("Download size"); value: root.fact("downloadSize") }
                    PropertyRow { label: i18n("Installed size"); value: root.info.installedSize || root.fact("size") }
                    PropertyRow { label: i18n("Website"); value: root.fact("homepage"); link: value }
                }
                Kirigami.Separator { visible: root.update; Layout.fillWidth: true }
                Kirigami.Heading { visible: root.update; text: i18n("Changes"); level: 4 }
                Kirigami.SelectableLabel {
                    visible: root.update
                    text: root.record?.changes || (details.loading ? i18n("Loading…") : i18n("This source doesn't provide release notes for this version."))
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }
        }
        Flow {
            id: buttons
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true
        }
    }
}
