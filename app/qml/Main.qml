import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.config as KConfig
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

Kirigami.AbstractApplicationWindow {
    id: root

    property string page: ""
    // The visited destinations, by key: they keep their state.
    property var visited: ({})
    // Asked for before the package sources were known.
    property string pendingPage: ""
    readonly property Item currentPage: overlay.depth > 0 ? overlay.currentItem as Item : destinations.current
    readonly property bool isArch: Store.system.family === "arch"
    readonly property var pages: ({
        home: "HomePage", discover: "DiscoverPage", search: "SearchPage", installed: "InstalledPage", updates: "UpdatesPage", history: "HistoryPage",
        repositories: "RepositoriesPage", flatpak: "FlatpakPage", snap: "SnapPage", arch: "BuildToolsPage", tools: "ToolsPage", news: "NewsPage"
    })

    function available(key: string): bool {
        // Known once the sources are.
        if (!Store.sources) {
            return false;
        }
        switch (key) {
        case "flatpak": return Store.sourceIndex("flatpak") >= 0;
        case "snap": return Store.sourceIndex("snap") >= 0;
        case "arch": return isArch || Store.sourceIndex("dnf") >= 0;
        case "news": return Boolean(Store.system.news);
        default: return key in pages;
        }
    }
    function open(key: string) {
        if (key === "update-all") {
            open("updates");
            Transactions.updateAll();
            return;
        }
        if (!available(key)) {
            key = "home";
        }
        overlay.clear(QQC2.StackView.Immediate);
        visited = Object.assign({}, visited, {[key]: true});
        page = key;
        currentPage?.forceActiveFocus();
    }
    function push(type: string, properties: var) {
        const component = Qt.createComponent("io.github.niruxx.athena", type);
        if (component.status !== Component.Ready) {
            console.warn(component.errorString());
            return;
        }
        overlay.push(component, Object.assign({canGoBack: true}, properties), QQC2.StackView.PushTransition);
        overlay.currentItem.forceActiveFocus();
    }
    function back() {
        if (overlay.depth === 1) {
            overlay.clear(QQC2.StackView.PopTransition);
        } else {
            overlay.popCurrentItem(QQC2.StackView.PopTransition);
        }
        currentPage?.forceActiveFocus();
    }
    function dialog(type: string, properties: var): var {
        const component = Qt.createComponent("io.github.niruxx.athena", type);
        if (component.status !== Component.Ready) {
            console.warn(component.errorString());
            return null;
        }
        const dialog = component.createObject(root.contentItem, properties);
        dialog.closed.connect(() => dialog.destroy(1000));
        dialog.open();
        return dialog;
    }

    // Athena draws its own title bar, in the row of the menus.
    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen
    // Buttons on the left go before the logo, where the folded sidebar has no room.
    readonly property var leftButtons: sidebar.collapsed ? [] : WindowFrame.left
    readonly property var rightButtons: sidebar.collapsed ? WindowFrame.left.concat(WindowFrame.right) : WindowFrame.right
    function toggleMaximized() {
        maximized ? showNormal() : showMaximized();
    }
    function showWindowMenu(item: Item, x: real, y: real) {
        windowMenu.popup(item, x, y);
    }
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    background: Rectangle {
        color: Kirigami.Theme.backgroundColor
        radius: Style.windowRadius
    }
    Binding { target: Style; property: "windowRadius"; value: root.maximized || WindowFrame.square ? 0 : Style.radiusLarge }
    Binding { target: Style; property: "controlsWidth"; value: controls.width + controls.anchors.rightMargin }

    Binding { target: Style; property: "leftControlsWidth"; value: leftControls.visible ? leftControls.width + leftControls.x : 0 }

    title: currentPage?.title ? i18nc("@title:window page, application", "%1 — Athena", currentPage.title) : "Athena"
    width: Kirigami.Units.gridUnit * 76
    height: Kirigami.Units.gridUnit * 50
    minimumWidth: Kirigami.Units.gridUnit * 26
    minimumHeight: Kirigami.Units.gridUnit * 22
    // The window comes back at its last size. Its place is up to the desktop.
    KConfig.WindowStateSaver { configGroupName: "MainWindow" }

    Component.onCompleted: Store.start()

    Connections {
        target: Store
        function onSystemChanged() {
            if (root.page === "") {
                root.open(root.pendingPage || Settings.startPage);
                if (!Settings.setupComplete && Store.sources.length > 0) {
                    root.dialog("SetupDialog", {});
                }
            }
        }
        function onToast(text) {
            root.showPassiveNotification(text, "long");
        }
        function onPageRequested(page) {
            if (Store.ready) {
                root.open(page);
            } else {
                root.pendingPage = page;
            }
        }
        function onProblem(title, text) {
            root.dialog("MessageDialog", {title: title, text: text});
        }
    }
    Connections {
        target: Nav
        function onPageRequested(page) { root.open(page); }
        function onPushed(type, properties) { root.push(type, properties); }
        function onDialogRequested(type, properties) { root.dialog(type, properties); }
        function onBackRequested() { root.back(); }
    }
    Connections {
        target: Transactions
        function onAttentionNeeded() { transactionDialog.open(); }
        function onAurReviewRequested(names) { root.dialog("AurReviewDialog", {names: names}); }
    }
    TransactionDialog { id: transactionDialog }

    // Closing the window mustn't cut a running package manager off.
    onClosing: close => {
        if (Transactions.running) {
            close.accepted = false;
            transactionDialog.open();
            showPassiveNotification(i18n("Athena can close once the running transaction has finished."), "long");
        }
    }

    // Menus.
    component PageAction: Kirigami.Action {
        property string key
        visible: root.available(key)
        onTriggered: root.open(key)
    }
    PageAction { id: homeAction; key: "home"; text: i18nc("@title", "Home"); icon.name: "go-home"; shortcut: "Alt+1" }
    PageAction { id: discoverAction; key: "discover"; text: i18nc("@title", "Discover"); icon.name: "compass"; shortcut: "Alt+2" }
    PageAction { id: searchAction; key: "search"; text: i18nc("@title", "Search"); icon.name: "search"; shortcut: "Alt+3" }
    PageAction { id: installedAction; key: "installed"; text: i18nc("@title", "Installed"); icon.name: "view-list-details"; shortcut: "Alt+4" }
    PageAction { id: updatesAction; key: "updates"; text: i18nc("@title", "Updates"); icon.name: "update-none"; shortcut: "Alt+5" }
    PageAction { id: historyAction; key: "history"; text: i18nc("@title", "History"); icon.name: "view-history"; shortcut: "Alt+6" }
    PageAction { id: repositoriesAction; key: "repositories"; text: i18nc("@title", "Repositories"); icon.name: "folder-remote" }
    PageAction { id: flatpakAction; key: "flatpak"; text: i18nc("@title", "Flatpak"); icon.name: "flatpak-discover" }
    PageAction { id: snapAction; key: "snap"; text: i18nc("@title", "Snap"); icon.name: "snap-store" }
    PageAction { id: archAction; key: "arch"; text: i18nc("@title", "Mirrors & Build Tools"); icon.name: "run-build" }
    PageAction { id: toolsAction; key: "tools"; text: i18nc("@title", "Tools"); icon.name: "configure" }
    PageAction { id: newsAction; key: "news"; text: Store.system.news?.name ?? i18nc("@title", "News"); icon.name: "news-subscribe" }

    Kirigami.Action {
        id: findAction
        text: i18nc("@action:inmenu", "Find")
        icon.name: "edit-find"
        shortcut: "Ctrl+F"
        onTriggered: root.currentPage?.find()
    }
    Kirigami.Action {
        id: reloadAction
        text: i18nc("@action:inmenu", "Reload")
        icon.name: "view-refresh"
        shortcut: "Ctrl+R"
        onTriggered: root.currentPage?.reload()
    }
    Shortcut { sequences: [StandardKey.Refresh]; onActivated: reloadAction.trigger() }
    Shortcut { sequences: [StandardKey.Back, "Escape"]; enabled: overlay.depth > 0; onActivated: root.back() }
    Kirigami.Action {
        id: preferencesAction
        text: i18nc("@action:inmenu", "Preferences…")
        icon.name: "configure"
        shortcut: "Ctrl+,"
        onTriggered: root.dialog("PreferencesDialog", {})
    }
    Kirigami.Action {
        id: closeAction
        text: i18nc("@action:inmenu", "Close Window")
        icon.name: "window-close"
        shortcut: "Ctrl+W"
        onTriggered: root.close()
    }
    Kirigami.Action {
        id: quitAction
        text: i18nc("@action:inmenu", "Quit")
        icon.name: "application-exit"
        shortcut: "Ctrl+Q"
        onTriggered: {
            if (Transactions.running) {
                root.close();
            } else {
                Qt.quit();
            }
        }
    }
    Kirigami.Action {
        id: updateAllAction
        text: i18nc("@action:inmenu", "Update Everything…")
        icon.name: "system-software-update"
        enabled: Store.updates.count > 0 && !Transactions.running
        onTriggered: Transactions.updateAll()
    }
    Kirigami.Action {
        id: checkAction
        text: i18nc("@action:inmenu", "Check for Updates")
        icon.name: "update-none"
        enabled: !Store.updatesLoading
        onTriggered: {
            root.open("updates");
            Store.loadUpdates();
        }
    }
    Kirigami.Action {
        id: refreshListsAction
        text: i18nc("@action:inmenu", "Update Package Lists…")
        icon.name: "view-refresh"
        enabled: !Transactions.running
        onTriggered: Transactions.named({what: "refresh"}, i18n("Update package lists"), i18n("Downloads the current package lists from every source."))
    }
    Kirigami.Action {
        id: groupsAction
        text: i18nc("@action:inmenu", "Package Groups")
        icon.name: "folder"
        visible: Array.from(Store.sources).some(source => source.native)
        onTriggered: root.push("GroupsPage", {})
    }
    Kirigami.Action {
        id: cleanupAction
        text: i18nc("@action:inmenu", "Free Up Space")
        icon.name: "edit-clear-all"
        onTriggered: root.push("CleanupPage", {})
    }
    Kirigami.Action {
        id: backupAction
        text: i18nc("@action:inmenu", "Backup & Restore")
        icon.name: "folder-sync"
        onTriggered: root.push("BackupPage", {})
    }
    Kirigami.Action {
        id: transferAction
        text: i18nc("@action:inmenu", "Export & Import")
        icon.name: "document-export"
        onTriggered: root.push("TransferPage", {})
    }
    Kirigami.Action {
        id: snapshotsAction
        text: i18nc("@action:inmenu", "Snapshots")
        icon.name: "camera-photo"
        onTriggered: root.push("SnapshotsPage", {})
    }
    Kirigami.Action {
        id: shortcutsAction
        text: i18nc("@action:inmenu", "Keyboard Shortcuts")
        icon.name: "configure-shortcuts"
        shortcut: "Ctrl+?"
        onTriggered: root.dialog("ShortcutsDialog", {})
    }
    Kirigami.Action {
        id: setupAction
        text: i18nc("@action:inmenu", "Run First-Time Setup Again")
        icon.name: "tools-wizard"
        onTriggered: root.dialog("SetupDialog", {})
    }
    Kirigami.Action {
        id: reportAction
        text: i18nc("@action:inmenu", "Report an Issue…")
        icon.name: "tools-report-bug"
        onTriggered: Store.openUrl("https://github.com/niruxx/Athena/issues")
    }
    Kirigami.Action {
        id: aboutAction
        text: i18nc("@action:inmenu", "About Athena")
        icon.name: "io.github.niruxx.Athena"
        onTriggered: root.dialog("AboutDialog", {})
    }

    component PageMenuItem: MenuEntry {
        visible: (action as Kirigami.Action)?.visible ?? true
        height: visible ? implicitHeight : 0
    }

    menuBar: QQC2.ToolBar {
        id: menuRow
        // Also the title bar: the sidebar's surface and the page's go on
        // behind it, and its empty space moves the window.
        readonly property real head: sidebar.width
        padding: 0
        implicitHeight: Style.titleBar
        background: Item {
            Rectangle {
                width: menuRow.head
                height: parent.height
                topLeftRadius: Style.windowRadius
                color: sidebar.color
                OrbitArt {
                    anchors.fill: parent
                    ground: sidebar.color
                    opacity: sidebar.unfolded
                    visible: opacity > 0
                    center: Qt.point(logo.x + logo.width / 2, logo.y + logo.height / 2)
                    progress: Math.max(0, Object.keys(root.pages).indexOf(root.page)) / (Object.keys(root.pages).length - 1)
                }
                // Goes on as the split's handle.
                Rectangle { anchors.left: parent.right; width: 1; height: parent.height; color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.1) }
            }
        }
        contentItem: Item {
            // Not in the background: the toolbar takes the mouse before that.
            WindowDrag { anchors.fill: parent; window: root }
            Image {
                id: logo
                readonly property real inset: root.leftButtons.length > 0 ? leftControls.x + leftControls.width + Kirigami.Units.smallSpacing : 0
                x: inset > 0 ? inset : Style.sidebarCollapsedWidth / 2 - width / 2 + Kirigami.Units.smallSpacing * sidebar.unfolded
                y: Math.round((parent.height - height) / 2)
                width: Math.round(Kirigami.Units.gridUnit * 1.5)
                height: width
                source: "qrc:/athena/io.github.niruxx.Athena.svg"
                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                Accessible.ignored: true
            }
            QQC2.Label {
                anchors.verticalCenter: parent.verticalCenter
                x: logo.x + logo.width + Kirigami.Units.largeSpacing
                width: Math.max(0, menuRow.head - x - Kirigami.Units.smallSpacing)
                visible: opacity > 0
                opacity: sidebar.unfolded
                text: "Athena"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
            QQC2.MenuBar {
                x: menuRow.head + Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                Kirigami.Theme.inherit: true
                background: null
                spacing: 2
                delegate: MenuTitle {}

                MenuPane {
                    title: i18nc("@title:menu", "&Store")
                    PageMenuItem { action: homeAction }
                    PageMenuItem { action: discoverAction }
                    PageMenuItem { action: searchAction }
                    QQC2.MenuSeparator {}
                    PageMenuItem { action: findAction }
                    PageMenuItem { action: reloadAction }
                    QQC2.MenuSeparator {}
                    PageMenuItem { action: preferencesAction }
                    PageMenuItem { action: closeAction }
                    PageMenuItem { action: quitAction }
                }
                MenuPane {
                    title: i18nc("@title:menu", "&Packages")
                    PageMenuItem { action: installedAction }
                    PageMenuItem { action: updatesAction }
                    PageMenuItem { action: historyAction }
                    PageMenuItem { action: groupsAction }
                    QQC2.MenuSeparator {}
                    PageMenuItem { action: checkAction }
                    PageMenuItem { action: updateAllAction }
                    PageMenuItem { action: refreshListsAction }
                }
                MenuPane {
                    title: i18nc("@title:menu", "&Tools")
                    PageMenuItem { action: repositoriesAction }
                    PageMenuItem { action: flatpakAction }
                    PageMenuItem { action: snapAction }
                    PageMenuItem { action: archAction }
                    QQC2.MenuSeparator {}
                    PageMenuItem { action: cleanupAction }
                    PageMenuItem { action: backupAction }
                    PageMenuItem { action: transferAction }
                    PageMenuItem { action: snapshotsAction }
                }
                MenuPane {
                    title: i18nc("@title:menu", "&Help")
                    PageMenuItem { action: newsAction }
                    PageMenuItem { action: shortcutsAction }
                    PageMenuItem { action: setupAction }
                    QQC2.MenuSeparator {}
                    PageMenuItem { action: reportAction }
                    PageMenuItem { action: aboutAction }
                }
            }
        }
    }

    QQC2.SplitView {
        id: split
        anchors.fill: parent

        Sidebar {
            id: sidebar
            readonly property bool narrow: root.width < Kirigami.Units.gridUnit * 50
            collapsed: Settings.sidebarCollapsed || narrow
            current: root.page
            model: [
                {title: i18nc("@title:group", "Store"), items: [homeAction, discoverAction, searchAction]},
                {title: i18nc("@title:group", "Management"), items: [installedAction, updatesAction, historyAction]},
                {title: i18nc("@title:group", "Sources"), items: [repositoriesAction, flatpakAction, snapAction, archAction, toolsAction]},
                {title: i18nc("@title:group", "News"), items: [newsAction]}
            ]
            badges: ({updates: Store.updates.count, news: Store.unreadNews})
            onCollapseRequested: collapse => Settings.sidebarCollapsed = collapse

            // Folding, every limit is the width it has reached.
            readonly property real reached: Style.sidebarCollapsedWidth + ((Settings.sidebarWidth || Style.sidebarWidth) - Style.sidebarCollapsedWidth) * unfolded
            QQC2.SplitView.minimumWidth: unfolded < 1 ? reached : Style.sidebarWidth * 0.8
            QQC2.SplitView.maximumWidth: unfolded < 1 ? reached : Style.sidebarWidth * 1.8
            QQC2.SplitView.preferredWidth: reached
            Connections {
                target: split
                function onResizingChanged() {
                    if (!split.resizing && !sidebar.collapsed) {
                        Settings.sidebarWidth = Math.round(sidebar.width);
                    }
                }
            }
        }

        Item {
            QQC2.SplitView.fillWidth: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Kirigami.InlineMessage {
                    visible: Boolean(Store.newRelease.version) && !dismissed
                    property bool dismissed: false
                    position: Kirigami.InlineMessage.Position.Header
                    type: Kirigami.MessageType.Information
                    text: i18n("Athena %1 is available.", Store.newRelease.version ?? "")
                    showCloseButton: true
                    onVisibleChanged: if (!visible && Store.newRelease.version) dismissed = true
                    actions: Kirigami.Action {
                        text: i18nc("@action:button", "View Release")
                        icon.name: "internet-services"
                        onTriggered: Store.openUrl(Store.newRelease.url)
                    }
                    Layout.fillWidth: true
                }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    LoadingState {
                        anchors.fill: parent
                        visible: !Store.ready
                        text: i18nc("@info:progress", "Looking for package managers…")
                    }
                    EmptyState {
                        anchors.fill: parent
                        visible: Store.ready && Store.sources.length === 0
                        iconName: "dialog-warning"
                        text: i18n("No Package Manager Found")
                        explanation: i18n("Athena works with pacman, DNF, APT, Flatpak, and Snap, and couldn't find any of them on this system.")
                    }
                    Item {
                        id: destinations
                        property Item current: null
                        anchors.fill: parent
                        // Gone at once for the keyboard, faded for the eye.
                        visible: (overlay.depth === 0 || opacity > 0) && Store.sources.length > 0
                        opacity: overlay.depth === 0 ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: overlay.depth === 0 ? Kirigami.Units.longDuration : Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }

                        Repeater {
                            model: Object.keys(root.pages)
                            Loader {
                                id: loader
                                required property string modelData
                                readonly property bool isCurrent: root.page === modelData
                                anchors.fill: parent
                                active: root.visited[modelData] ?? false
                                visible: isCurrent
                                focus: isCurrent
                                onActiveChanged: if (active) {
                                    source = "pages/" + root.pages[modelData] + ".qml";
                                }
                                onLoaded: if (isCurrent) destinations.current = item
                                onIsCurrentChanged: {
                                    if (isCurrent && item) {
                                        destinations.current = item;
                                    }
                                    if (isCurrent) {
                                        arrive.restart();
                                    }
                                }
                                transform: Translate { id: rise }
                                ParallelAnimation {
                                    id: arrive
                                    Appear { target: loader }
                                    NumberAnimation { target: rise; property: "y"; from: Kirigami.Units.gridUnit; to: 0; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }
                    QQC2.StackView {
                        id: overlay
                        anchors.fill: parent
                        // Still there while its last page leaves.
                        visible: depth > 0 || busy
                        readonly property real distance: Kirigami.Units.gridUnit * 3 * (mirrored ? -1 : 1)
                        component Fade: NumberAnimation { property: "opacity"; easing.type: Easing.OutCubic }
                        component Slide: NumberAnimation { property: "x"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                        // Deeper comes from the right, and back goes there.
                        pushEnter: Transition {
                            Fade { from: 0; to: 1; duration: Kirigami.Units.longDuration }
                            Slide { from: overlay.distance; to: 0 }
                        }
                        pushExit: Transition { Fade { from: 1; to: 0; duration: Kirigami.Units.shortDuration } }
                        popEnter: Transition {
                            Fade { from: 0; to: 1; duration: Kirigami.Units.longDuration }
                            Slide { from: -overlay.distance; to: 0 }
                        }
                        popExit: Transition {
                            Fade { from: 1; to: 0; duration: Kirigami.Units.shortDuration }
                            Slide { from: 0; to: overlay.distance; duration: Kirigami.Units.shortDuration }
                        }
                    }
                }
            }
        }
    }

    footer: StatusBar {
        pageStatus: root.currentPage?.status ?? ""
        onTransactionClicked: transactionDialog.open()
    }

    // Above dialogs too, as a title bar from the desktop would be.
    Item {
        id: frame
        parent: QQC2.Overlay.overlay.parent
        anchors.fill: parent
        z: QQC2.Overlay.overlay.z + 1

        WindowDrag {
            visible: Nav.dialogs > 0
            width: parent.width
            height: Style.titleBar
            window: root
        }
        WindowButtons {
            id: leftControls
            x: Kirigami.Units.largeSpacing
            y: (Style.titleBar - height) / 2
            window: root
            names: root.leftButtons
        }
        WindowButtons {
            id: controls
            anchors.right: parent.right
            anchors.rightMargin: Kirigami.Units.largeSpacing
            y: (Style.titleBar - height) / 2
            window: root
            names: root.rightButtons
        }
        Rectangle {
            anchors.fill: parent
            visible: !root.maximized && !WindowFrame.square
            color: "transparent"
            radius: Style.windowRadius
            border.width: 1
            border.color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.18)
        }
        WindowEdges {
            anchors.fill: parent
            visible: !root.maximized
            window: root
        }
    }
    MenuPane {
        id: windowMenu
        MenuEntry { text: i18nc("@action:button window", "Minimize"); icon.name: "window-minimize"; onTriggered: root.showMinimized() }
        MenuEntry { text: root.maximized ? i18nc("@action:button window", "Restore") : i18nc("@action:button window", "Maximize"); icon.name: root.maximized ? "window-restore" : "window-maximize"; onTriggered: root.toggleMaximized() }
        QQC2.MenuSeparator {}
        MenuEntry { text: i18nc("@action:button window", "Close Window"); icon.name: "window-close"; onTriggered: root.close() }
    }
}
