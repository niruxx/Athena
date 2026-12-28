import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The distribution's news beside the notice being read.
AppPage {
    id: root

    property string openId: ""
    readonly property var shown: Array.from(Store.news).filter(item => (item.title + " " + item.text).toLowerCase().includes(search.text.trim().toLowerCase())
        && (!unreadOnly.checked || item.id === openId || Store.newsUnread(item.id)))
    readonly property var article: Array.from(Store.news).find(item => item.id === openId) ?? null
    readonly property bool split: width > Kirigami.Units.gridUnit * 46

    function show(id: string) {
        openId = id;
        Store.markNewsRead([id]);
    }
    function find() { search.forceActiveFocus(); }
    function reload() { Store.loadNews(); }

    title: Store.system.news?.name ?? i18nc("@title", "News")
    iconName: "news-subscribe"
    subtitle: Store.unreadNews > 0 ? i18np("%1 unread notice", "%1 unread notices", Store.unreadNews) : i18n("Everything read")
    actions: [
        PushButton {
            text: i18nc("@action:button", "Mark All Read")
            icon.name: "mail-mark-read"
            enabled: Store.unreadNews > 0
            onClicked: Store.markNewsRead(Array.from(Store.news).map(item => item.id))
        },
        ToolbarButton {
            text: i18nc("@action:button", "Reload")
            icon.name: "view-refresh"
            enabled: !Store.newsLoading
            onClicked: root.reload()
        }
    ]
    Kirigami.InlineMessage {
        visible: Store.newsError !== "" && Store.news.length > 0
        type: Kirigami.MessageType.Warning
        text: Store.newsError
        Layout.fillWidth: true
    }
    RowLayout {
        visible: root.split || !root.article
        Layout.fillWidth: true
        SearchBox {
            id: search
            focusSequence: ""
            placeholderText: i18n("Search news…")
            Layout.fillWidth: true
        }
        CheckItem { id: unreadOnly; text: i18nc("@option:check", "Unread only") }
    }
    RowLayout {
        visible: Store.news.length > 0
        spacing: Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        Layout.fillHeight: true
        Pane {
            visible: root.split || !root.article
            clip: true
            Layout.fillWidth: true
            Layout.preferredWidth: 2
            Layout.fillHeight: true
            ListView {
                anchors.fill: parent
                anchors.margins: 1
                model: root.shown
                clip: true
                activeFocusOnTab: true
                boundsBehavior: Flickable.StopAtBounds
                QQC2.ScrollBar.vertical: SlimBar {}
                delegate: QQC2.ItemDelegate {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool unread: Store.unreadNews > 0 && Store.newsUnread(modelData.id)
                    readonly property bool current: root.openId === modelData.id
                    width: ListView.view.width - ListView.view.QQC2.ScrollBar.vertical.width
                    text: modelData.title
                    Accessible.name: unread ? i18nc("accessible name", "Unread: %1", text) : text
                    onClicked: root.show(modelData.id)
                    Keys.onReturnPressed: click()
                    leftInset: 0
                    rightInset: 0
                    topInset: 0
                    bottomInset: 0
                    leftPadding: Kirigami.Units.largeSpacing * 1.5
                    rightPadding: Kirigami.Units.largeSpacing * 1.5
                    topPadding: Kirigami.Units.largeSpacing
                    bottomPadding: Kirigami.Units.largeSpacing
                    background: RowFace {
                        separated: row.index > 0
                        fill: row.current ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, row.hovered || row.visualFocus ? 0.08 : 0)
                    }
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        Rectangle {
                            opacity: row.unread ? 1 : 0
                            color: row.current ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.highlightColor
                            radius: width / 2
                            implicitWidth: Kirigami.Units.smallSpacing * 2
                            implicitHeight: implicitWidth
                        }
                        ColumnLayout {
                            spacing: 0
                            QQC2.Label {
                                text: row.text
                                textFormat: Text.PlainText
                                font.weight: row.unread ? Font.DemiBold : Font.Normal
                                color: row.current ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            QQC2.Label {
                                text: row.modelData.date
                                color: row.current ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
                                font: Kirigami.Theme.smallFont
                            }
                        }
                    }
                }
            }
        }
        Pane {
            visible: root.split || root.article
            Layout.fillWidth: true
            Layout.preferredWidth: 3
            Layout.fillHeight: true
            EmptyState {
                anchors.fill: parent
                visible: !root.article
                iconName: "news-subscribe"
                text: i18n("Choose a notice to read it")
            }
            Connections {
                target: root
                function onOpenIdChanged() { appear.restart(); }
            }
            Appear { id: appear; target: reader }
            ColumnLayout {
                id: reader
                anchors.fill: parent
                anchors.margins: Kirigami.Units.gridUnit
                visible: root.article !== null
                spacing: Kirigami.Units.largeSpacing
                RowLayout {
                    readonly property int index: root.shown.findIndex(item => item.id === root.openId)
                    id: steps
                    ToolbarButton { visible: !root.split; text: i18nc("@action:button", "Back to the list"); icon.name: "go-previous"; onClicked: root.openId = "" }
                    QQC2.Label {
                        text: [Store.system.news?.site, root.article?.date].filter(Boolean).join(" · ")
                        color: Kirigami.Theme.disabledTextColor
                        Layout.fillWidth: true
                    }
                    ToolbarButton { text: i18nc("@action:button", "Newer"); icon.name: "go-up"; enabled: steps.index > 0; onClicked: root.show(root.shown[steps.index - 1].id) }
                    ToolbarButton { text: i18nc("@action:button", "Older"); icon.name: "go-down"; enabled: steps.index >= 0 && steps.index < root.shown.length - 1; onClicked: root.show(root.shown[steps.index + 1].id) }
                }
                Kirigami.Heading {
                    text: root.article?.title ?? ""
                    textFormat: Text.PlainText
                    level: 2
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Kirigami.Separator { Layout.fillWidth: true }
                ScrollArea {
                    id: scroll
                    contentWidth: availableWidth
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Kirigami.SelectableLabel {
                        width: scroll.availableWidth
                        text: root.article?.text || i18n("This notice has no summary. Open the original to read it.")
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                    }
                }
                PushButton {
                    text: i18nc("@action:button %1 is a website", "Read on %1", Store.system.news?.site ?? "")
                    icon.name: "internet-services"
                    onClicked: Store.openUrl(root.article.url)
                }
            }
        }
    }
    LoadingState {
        visible: Store.news.length === 0 && Store.newsLoading
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    EmptyState {
        visible: Store.news.length === 0 && !Store.newsLoading
        iconName: "news-subscribe"
        text: Store.newsError !== "" ? i18n("The news couldn't be loaded") : i18n("No news")
        explanation: Store.newsError
        action: Kirigami.Action { text: i18nc("@action:button", "Try Again"); icon.name: "view-refresh"; onTriggered: root.reload() }
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
