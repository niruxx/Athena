import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// One package or application, from one source at a time.
AppPage {
    id: root

    required property var record
    // The offer shown, which the source picker changes.
    property var choice: record
    readonly property var info: details.value ?? choice
    readonly property bool installed: info.installed ?? false
    readonly property string sourceKey: choice.sourceKey ?? ""
    readonly property var pending: Store.updates.count > 0 ? Store.updateFor(choice.source, choice.name) : ({})
    readonly property bool hasUpdate: installed && Object.keys(pending).length > 0
    readonly property bool nativePackage: ["pacman", "apt", "dnf"].includes(sourceKey)
    readonly property bool busy: Transactions.running || details.loading

    function load() {
        details.load("details", {source: choice.source, name: choice.name, repository: choice.repository, installRef: choice.installRef, architecture: choice.architecture});
    }
    function act(kind: string) {
        // The record the actions are bound to is the picked offer, with its
        // installation and branch.
        Transactions.perform(kind, [Object.assign({}, choice, {title: info.title || choice.title})]);
    }

    headerVisible: true
    title: info.title || record.title || record.name
    status: details.loading ? i18n("Loading details…") : ""
    // Later, because "info" depends on both.
    onChoiceChanged: Qt.callLater(load)
    Component.onCompleted: alternatives.load("alternatives", {source: record.source, name: record.name, repository: record.repository, installRef: record.installRef, architecture: record.architecture})
    function reload() { load(); }

    Request { id: details }
    Request { id: alternatives }
    Connections {
        target: Store
        function onPackagesChanged() { root.load(); }
    }

    Kirigami.InlineMessage {
        visible: details.error !== ""
        type: Kirigami.MessageType.Error
        text: details.error
        Layout.fillWidth: true
    }
    QQC2.ScrollView {
        id: scroll
        contentWidth: availableWidth
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Kirigami.Units.gridUnit

            Pane {
                implicitHeight: hero.implicitHeight + Kirigami.Units.gridUnit * 2
                Layout.fillWidth: true
                RowLayout {
                    id: hero
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.gridUnit }
                    spacing: Kirigami.Units.gridUnit
                    AppIcon {
                        source: root.info.icon ?? ""
                        name: root.record.name
                        size: Kirigami.Units.iconSizes.huge
                        Layout.alignment: Qt.AlignTop
                    }
                    ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Heading {
                            text: root.title
                            level: 1
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            text: root.info.summary || root.record.summary || ""
                            visible: text !== ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                        RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            Kirigami.Icon {
                                source: root.hasUpdate ? "update-none" : root.installed ? "data-success" : "download"
                                implicitWidth: Kirigami.Units.iconSizes.small
                                implicitHeight: Kirigami.Units.iconSizes.small
                            }
                            QQC2.Label {
                                text: details.loading && !details.loaded ? i18n("Checking…")
                                    : root.hasUpdate ? i18n("Update available: %1", root.pending.availableVersion)
                                    : root.installed ? i18n("Installed") : i18n("Not installed")
                                color: root.installed ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                            }
                            QQC2.Label {
                                visible: text !== ""
                                text: root.info.developer || ""
                                color: Kirigami.Theme.disabledTextColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                    ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 13
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 13
                        Layout.alignment: Qt.AlignTop

                        QQC2.ComboBox {
                            id: picker
                            readonly property var offers: alternatives.value?.offers ?? [root.record]
                            visible: offers.length > 1 || alternatives.loading
                            enabled: !alternatives.loading
                            model: Array.from(offers).map(o => [Store.sourceLabel(o.source), o.repository, o.name !== root.record.name ? o.name : "", o.branch && o.branch !== "stable" ? o.branch : ""].filter(Boolean).join(" · "))
                            Accessible.name: i18nc("@label", "Install from")
                            QQC2.ToolTip.text: i18n("Where to install it from")
                            QQC2.ToolTip.visible: hovered
                            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                            onActivated: index => root.choice = offers[index]
                            Connections {
                                target: alternatives
                                function onDone(value) { picker.currentIndex = value.selected; }
                            }
                            Layout.fillWidth: true
                        }
                        AccentButton {
                            visible: !root.installed
                            text: i18nc("@action:button", "Install")
                            icon.name: "download"
                            enabled: !root.busy && details.loaded
                            onClicked: root.act("install")
                            Layout.fillWidth: true
                        }
                        AccentButton {
                            visible: root.hasUpdate
                            // pacman can only update everything.
                            text: root.sourceKey === "pacman" ? i18nc("@action:button", "Update System…") : i18nc("@action:button", "Update")
                            icon.name: "system-software-update"
                            enabled: !root.busy
                            onClicked: root.act("update")
                            Layout.fillWidth: true
                        }
                        AccentButton {
                            visible: root.installed && DesktopIndex.revision >= 0 && DesktopIndex.canOpen(root.choice.name)
                            text: i18nc("@action:button", "Open")
                            icon.name: "media-playback-start"
                            filled: !root.hasUpdate
                            onClicked: DesktopIndex.open(root.choice.name)
                            Layout.fillWidth: true
                        }
                        RowLayout {
                            visible: root.installed
                            QQC2.Button {
                                text: i18nc("@action:button", "Remove…")
                                icon.name: "edit-delete"
                                enabled: !root.busy
                                onClicked: root.act("remove")
                                Layout.fillWidth: true
                            }
                            QQC2.Button {
                                id: more
                                text: i18nc("@action:button", "More")
                                icon.name: "overflow-menu"
                                display: QQC2.AbstractButton.IconOnly
                                Accessible.name: text
                                onClicked: moreMenu.popup(more, 0, more.height)
                            }
                        }
                        QQC2.Button {
                            id: moreNotInstalled
                            visible: !root.installed && details.loaded
                            text: i18nc("@action:button", "More")
                            icon.name: "overflow-menu"
                            flat: true
                            onClicked: moreMenu.popup(moreNotInstalled, 0, moreNotInstalled.height)
                            Layout.fillWidth: true
                        }
                    }
                }
                QQC2.Menu {
                    id: moreMenu
                    component Entry: QQC2.MenuItem { height: visible ? implicitHeight : 0 }
                    Entry { visible: root.installed; text: i18nc("@action:inmenu", "Reinstall…"); icon.name: "view-refresh"; enabled: !root.busy; onTriggered: root.act("reinstall") }
                    Entry { text: i18nc("@action:inmenu", "Download…"); icon.name: "document-save"; onTriggered: Nav.dialog("DownloadDialog", {records: [root.choice]}) }
                    Entry { visible: root.sourceKey === "pacman"; text: i18nc("@action:inmenu", "Other Versions…"); icon.name: "view-history"; onTriggered: Nav.dialog("VersionsDialog", {name: root.choice.name}) }
                    Entry { visible: ["pacman", "aur"].includes(root.sourceKey) && Store.system.family === "arch"; text: i18nc("@action:inmenu", "View Build Files…"); icon.name: "text-x-script"; onTriggered: Nav.dialog("BuildFilesDialog", {name: root.choice.name, aur: root.sourceKey === "aur"}) }
                    Entry { visible: root.sourceKey === "flatpak" && root.installed; text: i18nc("@action:inmenu", "Edit Permissions and Data…"); icon.name: "preferences-security"; onTriggered: Nav.push("FlatpakAppPage", {app: root.choice.name, title: root.title, icon: root.info.icon ?? ""}) }
                    Entry { visible: root.sourceKey === "snap" && root.installed; text: i18nc("@action:inmenu", "Manage Snap…"); icon.name: "configure"; onTriggered: Nav.push("SnapAppPage", {name: root.choice.name, title: root.title, icon: root.info.icon ?? ""}) }
                    Entry { text: i18nc("@action:inmenu", "Copy Name"); icon.name: "edit-copy"; onTriggered: Store.copy(root.choice.name) }
                }
            }

            ColumnLayout {
                id: screenshots
                visible: gallery.count > 0
                onVisibleChanged: if (visible) galleryAppears.restart()
                Appear { id: galleryAppears; target: screenshots }
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true
                Kirigami.Heading { text: i18n("Screenshots"); level: 4 }
                ListView {
                    id: gallery
                    model: root.info.screenshots ?? []
                    orientation: ListView.Horizontal
                    spacing: Kirigami.Units.largeSpacing
                    clip: true
                    activeFocusOnTab: true
                    boundsBehavior: Flickable.StopAtBounds
                    implicitHeight: Kirigami.Units.gridUnit * 14
                    Keys.onReturnPressed: Nav.dialog("ScreenshotDialog", {screenshots: model, index: currentIndex})
                    QQC2.ScrollBar.horizontal: QQC2.ScrollBar {}
                    delegate: QQC2.AbstractButton {
                        id: thumbnail
                        required property string modelData
                        required property int index
                        height: ListView.view.height - Kirigami.Units.gridUnit
                        Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                        width: picture.status === Image.Ready ? Math.min(picture.implicitWidth / picture.implicitHeight * height, height * 2.4) : height * 1.6
                        Accessible.name: i18n("Screenshot %1", index + 1)
                        onClicked: Nav.dialog("ScreenshotDialog", {screenshots: gallery.model, index: index})
                        background: Pane { border.color: thumbnail.visualFocus || thumbnail.ListView.isCurrentItem && gallery.activeFocus ? Kirigami.Theme.focusColor : Kirigami.Theme.alternateBackgroundColor }
                        contentItem: Image {
                            id: picture
                            source: "image://athena/screenshot/" + encodeURIComponent(thumbnail.modelData)
                            sourceSize.height: Kirigami.Units.gridUnit * 14 * Screen.devicePixelRatio
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                            onStatusChanged: if (status === Image.Ready) pictureAppears.restart()
                            Appear { id: pictureAppears; target: picture }
                            QQC2.BusyIndicator { anchors.centerIn: parent; visible: picture.status === Image.Loading; running: visible }
                            Kirigami.Icon { anchors.centerIn: parent; visible: picture.status === Image.Error; source: "image-missing" }
                        }
                    }
                    Layout.fillWidth: true
                }
            }

            GridLayout {
                id: columns
                Connections {
                    target: details
                    function onDone() { columnsAppear.restart(); }
                }
                Appear { id: columnsAppear; target: columns; from: 0.3 }
                columns: scroll.availableWidth > Kirigami.Units.gridUnit * 44 ? 2 : 1
                columnSpacing: Kirigami.Units.gridUnit
                rowSpacing: Kirigami.Units.gridUnit
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: Kirigami.Units.gridUnit
                    Layout.alignment: Qt.AlignTop
                    Layout.fillWidth: true
                    ColumnLayout {
                        visible: description.text !== ""
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Heading { text: i18n("Description"); level: 4 }
                        Kirigami.SelectableLabel {
                            id: description
                            text: root.info.description || ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                    }
                    ColumnLayout {
                        visible: Boolean(root.info.release?.notes)
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Heading {
                            text: i18nc("version, date", "What's new in %1 (%2)", root.info.release?.version ?? "", Store.formatDate(root.info.release?.timestamp ?? 0) || i18n("no date"))
                            level: 4
                        }
                        Kirigami.SelectableLabel {
                            text: root.info.release?.notes ?? ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }
                    }
                    Section {
                        visible: (root.info.sandbox ?? []).length > 0
                        title: i18n("Sandbox access")
                        description: i18n("What this Flatpak can reach outside its sandbox.")
                        actions: QQC2.Button {
                            text: i18nc("@action:button", "Edit Permissions…")
                            onClicked: Nav.push("FlatpakAppPage", {app: root.choice.name, title: root.title, icon: root.info.icon ?? ""})
                        }
                        Repeater {
                            model: root.info.sandbox ?? []
                            SectionRow {
                                required property var modelData
                                title: ({shared: i18n("Network and shared resources"), sockets: i18n("Display, sound and services"), devices: i18n("Devices"), files: i18n("Files"), session: i18n("Session services"), system: i18n("System services")})[modelData.kind] ?? modelData.kind
                                subtitle: Array.from(modelData.values).join(", ")
                                iconName: modelData.broad ? "data-warning" : "data-success"
                                warning: modelData.broad
                                Accessible.description: (modelData.broad ? i18n("Broad access") + ": " : "") + subtitle
                            }
                        }
                    }
                }
                Pane {
                    implicitHeight: facts.implicitHeight + Kirigami.Units.gridUnit * 1.5
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
                    Layout.maximumWidth: parent.columns === 2 ? Kirigami.Units.gridUnit * 22 : -1
                    Layout.fillWidth: true
                    ColumnLayout {
                        id: facts
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.gridUnit * 0.75 }
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Heading { text: i18n("Information"); level: 4 }
                        PropertyRow { label: i18n("Package"); value: root.choice.name }
                        PropertyRow { label: i18n("Installed"); value: root.info.installedVersion || "" }
                        PropertyRow { label: i18n("Available"); value: root.info.availableVersion || root.pending.availableVersion || "" }
                        PropertyRow { label: i18n("Source"); value: Store.sourceLabel(root.choice.source) }
                        PropertyRow { label: i18n("Repository"); value: root.info.repository || "" }
                        PropertyRow { label: i18n("Branch"); value: (root.choice.installRef ?? "").split("/")[3] ?? "" }
                        PropertyRow { label: i18n("Architecture"); value: root.info.architecture || "" }
                        PropertyRow { label: i18n("Download size"); value: root.info.downloadSize || "" }
                        PropertyRow { label: i18n("Installed size"); value: root.info.installedSize || root.info.size || "" }
                        PropertyRow { label: i18n("License"); value: root.info.licenses || "" }
                        PropertyRow { label: i18n("Developer"); value: root.info.developer || "" }
                        PropertyRow { label: i18n("Maintainer"); value: root.info.maintainer || "" }
                        PropertyRow { label: i18n("Built"); value: root.info.buildDate || "" }
                        PropertyRow { label: i18n("Groups"); value: root.nativePackage ? Array.from(root.info.groups ?? []).join(", ") : "" }
                        PropertyRow { label: i18n("Website"); value: root.info.homepage || ""; link: value }
                        PropertyRow { label: i18n("Depends on"); value: Array.from(root.info.dependencies ?? []).join(", ") }
                    }
                }
            }
        }
    }
}
