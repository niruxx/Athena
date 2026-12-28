import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// First-run setup: sources, preferences, and what finishing will change. It
// fills the window, with a slow night sky behind its steps. The sky's color is
// one that doesn't fade when the window isn't in use.
QQC2.Popup {
    id: root

    readonly property var support: Store.system.support ?? ({})
    property bool flatpak: support.flatpak?.installed ?? false
    property bool snap: support.snap?.installed ?? false
    // Where the user is, and what's drawn: that follows once the old step has left.
    property int step: 0
    property int shownStep: 0
    readonly property int direction: step >= shownStep ? 1 : -1
    readonly property bool last: step === steps.length - 1
    readonly property var steps: [
        {title: i18nc("@title:window", "Welcome to Athena"), text: i18n("One place for every package on your system: your distribution, Flatpak and Snap together.")},
        {icon: "folder-remote", title: i18n("Choose your sources"), text: i18n("Your distribution's package manager is detected automatically. Installing another source asks for your password.")},
        {icon: "configure", title: i18n("Make it yours"), text: i18n("A few common choices. Everything else is in Preferences.")},
        {icon: "checkmark", title: i18n("Ready to go"), text: i18n("Finish applies these choices. Anything that installs software asks for your password first.")}
    ]
    readonly property var changes: {
        const list = {};
        for (const [key, wanted] of [["flatpak", flatpak], ["snap", snap]]) {
            if (wanted !== (support[key]?.installed ?? false)) {
                list[key] = wanted ? "install" : "remove";
            }
        }
        return list;
    }
    function next() {
        if (!last) {
            step++;
        } else if (!Transactions.running) {
            finish();
        }
    }
    function previous() {
        if (step > 0) {
            step--;
        }
    }
    function finish() {
        if (Object.keys(changes).length > 0) {
            // Setup is complete once the sources are.
            Transactions.named(Object.assign({what: "support"}, changes), i18n("Configure package sources"), i18n("Restart Athena afterwards to detect the new sources."), Object.values(changes).includes("remove"));
            waiting.enabled = true;
        } else {
            Settings.setupComplete = true;
            close();
        }
    }

    parent: QQC2.Overlay.overlay
    width: parent?.width ?? 0
    height: parent?.height ?? 0
    padding: 0
    margins: 0
    modal: true
    dim: false
    focus: true
    closePolicy: QQC2.Popup.NoAutoClose
    onStepChanged: turn.restart()
    onAboutToShow: arrive.start()
    onOpened: forward.forceActiveFocus()

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.normal; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Style.normal; easing.type: Easing.InCubic }
        NumberAnimation { target: orbits; property: "scale"; to: 1.6; duration: Style.normal; easing.type: Easing.InCubic }
    }

    Connections {
        id: waiting
        enabled: false
        target: Transactions
        function onFinished(ok) {
            waiting.enabled = false;
            if (ok) {
                Settings.setupComplete = true;
                root.close();
            }
        }
    }

    ParallelAnimation {
        id: arrive
        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: Style.slow * 2; easing.type: Easing.OutCubic }
        NumberAnimation { target: badge; property: "scale"; from: 0.5; to: 1; duration: Style.slow * 2; easing.type: Easing.OutBack }
        NumberAnimation { target: orbits; property: "scale"; from: 0.4; to: 1; duration: Style.slow * 3; easing.type: Easing.OutCubic }
        NumberAnimation { target: controls; property: "opacity"; from: 0; to: 1; duration: Style.slow * 3; easing.type: Easing.InCubic }
    }
    SequentialAnimation {
        id: turn
        // One way out and the other way in. Decided as the step changes.
        property int way: 1
        ScriptAction { script: { arrive.complete(); turn.way = root.direction; } }
        ParallelAnimation {
            NumberAnimation { target: content; property: "opacity"; to: 0; duration: Style.fast; easing.type: Easing.InCubic }
            NumberAnimation { target: slide; property: "x"; to: -36 * turn.way; duration: Style.fast; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                root.shownStep = root.step;
                scroll.contentY = 0;
                slide.x = 48 * turn.way;
                badge.scale = 0.6;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: content; property: "opacity"; to: 1; duration: Style.normal; easing.type: Easing.OutCubic }
            NumberAnimation { target: slide; property: "x"; to: 0; duration: Style.slow; easing.type: Easing.OutCubic }
            NumberAnimation { target: badge; property: "scale"; to: 1; duration: Style.slow; easing.type: Easing.OutBack }
        }
    }

    // A step's rows, which rise in one after the other.
    component Rows: Section {
        id: rows
        property int step: 0
        readonly property bool shown: root.shownStep === step
        visible: shown
        opacity: 0
        transform: Translate { id: rise; y: Kirigami.Units.gridUnit }
        onShownChanged: shown ? rising.restart() : opacity = 0
        Component.onCompleted: if (shown) rising.start()
        SequentialAnimation {
            id: rising
            PropertyAction { target: rows; property: "opacity"; value: 0 }
            PropertyAction { target: rise; property: "y"; value: Kirigami.Units.gridUnit }
            PauseAnimation { duration: Style.fast }
            ParallelAnimation {
                NumberAnimation { target: rows; property: "opacity"; to: 1; duration: Style.slow; easing.type: Easing.OutCubic }
                NumberAnimation { target: rise; property: "y"; to: 0; duration: Style.slow; easing.type: Easing.OutCubic }
            }
        }
    }

    background: Rectangle {
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        color: Kirigami.Theme.backgroundColor
        radius: Style.windowRadius
    }
    contentItem: FocusScope {
        id: scene
        Accessible.role: Accessible.Dialog
        Accessible.name: root.steps[0].title
        Keys.onRightPressed: root.next()
        Keys.onLeftPressed: root.previous()

        Item {
            id: sky
            anchors.fill: parent
            clip: true
            Repeater {
                model: 28
                Rectangle {
                    id: star
                    required property int index
                    x: sky.width * ((index * 0.6180339) % 1)
                    y: sky.height * ((index * 0.7548777 + 0.13) % 1)
                    width: 2 + index % 2
                    height: width
                    radius: width / 2
                    color: Kirigami.Theme.focusColor
                    opacity: 0.25
                    SequentialAnimation on opacity {
                        running: Style.animated && root.visible
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.7; duration: 1400 + star.index % 7 * 320; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.1; duration: 1700 + star.index % 5 * 380; easing.type: Easing.InOutSine }
                    }
                }
            }
            Item {
                id: orbits
                x: sky.width / 2
                y: scroll.y + content.y + hero.y + hero.height / 2 - scroll.contentY
                Behavior on y { enabled: turn.running; NumberAnimation { duration: Style.slow; easing.type: Easing.OutCubic } }
                Shape {
                    x: -260
                    y: -260
                    width: 520
                    height: 520
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: RadialGradient {
                            centerX: 260; centerY: 260; focalX: 260; focalY: 260; centerRadius: 260
                            GradientStop { position: 0; color: Qt.alpha(Kirigami.Theme.focusColor, 0.26) }
                            GradientStop { position: 1; color: Qt.alpha(Kirigami.Theme.focusColor, 0) }
                        }
                        PathAngleArc { centerX: 260; centerY: 260; radiusX: 260; radiusY: 260; startAngle: 0; sweepAngle: 360 }
                    }
                }
                Repeater {
                    model: [{size: 210, dot: 9, time: 11000}, {size: 320, dot: 6, time: 19000}, {size: 450, dot: 11, time: 31000}]
                    Rectangle {
                        id: ring
                        required property var modelData
                        required property int index
                        x: -width / 2
                        y: -height / 2
                        width: modelData.size
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.focusColor, 0.4 - index * 0.09)
                        rotation: 130 * index + 40
                        Rectangle {
                            x: (ring.width - width) / 2
                            y: -height / 2
                            width: ring.modelData.dot
                            height: width
                            radius: width / 2
                            color: Kirigami.Theme.focusColor
                        }
                        RotationAnimation on rotation {
                            running: Style.animated && root.visible
                            loops: Animation.Infinite
                            from: 130 * ring.index + 40
                            to: from + (ring.index === 1 ? -360 : 360)
                            duration: ring.modelData.time
                        }
                    }
                }
            }
        }

        Flickable {
            id: scroll
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: controls.top; topMargin: Style.control + Kirigami.Units.largeSpacing * 2; bottomMargin: Kirigami.Units.largeSpacing }
            contentWidth: width
            contentHeight: content.implicitHeight
            interactive: contentHeight > height
            clip: interactive
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: SlimBar {}
            Kirigami.WheelHandler { target: scroll }

            ColumnLayout {
                id: content
                x: (scroll.width - width) / 2
                y: Math.max(0, (scroll.height - implicitHeight) / 2)
                width: Math.min(scroll.width - Kirigami.Units.gridUnit * 3, Kirigami.Units.gridUnit * 30)
                spacing: Kirigami.Units.largeSpacing * 1.5
                transform: Translate { id: slide }

                Item {
                    id: hero
                    readonly property bool logo: root.shownStep === 0
                    implicitWidth: Kirigami.Units.gridUnit * 8
                    implicitHeight: Kirigami.Units.gridUnit * (logo ? 7 : 4)
                    Layout.alignment: Qt.AlignHCenter
                    Item {
                        id: badge
                        anchors.fill: parent
                        Image {
                            anchors.centerIn: parent
                            visible: hero.logo
                            width: Kirigami.Units.gridUnit * 6.5
                            height: width
                            source: "qrc:/athena/io.github.niruxx.Athena.svg"
                            sourceSize: Qt.size(width * 2, height * 2)
                            mipmap: true
                            Accessible.ignored: true
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            visible: !hero.logo
                            width: Kirigami.Units.gridUnit * 2.9
                            height: width
                            source: hero.logo ? "" : root.steps[root.shownStep].icon + "-symbolic"
                            fallback: root.steps[root.shownStep].icon ?? ""
                            isMask: true
                            color: Kirigami.Theme.linkColor
                        }
                    }
                    transform: Translate { id: drift }
                    SequentialAnimation {
                        running: Style.animated && root.visible
                        loops: Animation.Infinite
                        NumberAnimation { target: drift; property: "y"; to: -5; duration: 1900; easing.type: Easing.InOutSine }
                        NumberAnimation { target: drift; property: "y"; to: 5; duration: 1900; easing.type: Easing.InOutSine }
                    }
                }
                Kirigami.Heading {
                    text: root.steps[root.shownStep].title
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2.1
                    font.weight: Font.Bold
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                QQC2.Label {
                    text: root.steps[root.shownStep].text
                    color: Kirigami.Theme.disabledTextColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.08
                    lineHeight: 1.2
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                QQC2.Label {
                    visible: root.shownStep === 0 && text !== ""
                    text: [Store.system.system].concat(Array.from(Store.sources).map(source => source.label)).filter(Boolean).join(" · ")
                    color: Kirigami.Theme.linkColor
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                Rows {
                    step: 0
                    SectionRow { iconName: "search"; title: i18n("Discover and search everywhere"); subtitle: i18n("Browse apps with sizes and sources, or search every package manager at once.") }
                    SectionRow { iconName: "system-software-update"; title: i18n("Updates in one place"); subtitle: i18n("See every pending update by source, then update everything or just what you choose.") }
                    SectionRow { iconName: "security-high"; title: i18n("Safe by default"); subtitle: i18n("Every change is previewed first, AUR builds are reviewed, and Flatpak permissions are yours to edit.") }
                }
                Rows {
                    step: 1
                    SwitchRow {
                        title: "Flatpak"
                        subtitle: i18n("Sandboxed desktop apps from Flathub, with permissions you control.")
                        active: root.flatpak
                        enabled: Boolean(root.support.flatpak?.installed || root.support.flatpak?.canInstall)
                        onRequested: active => root.flatpak = active
                    }
                    SwitchRow {
                        title: "Snap"
                        subtitle: i18n("Canonical's app store. Only shown in Athena when snapd is installed.")
                        active: root.snap
                        enabled: Boolean(root.support.snap?.installed || root.support.snap?.canInstall)
                        onRequested: active => root.snap = active
                    }
                    SwitchRow {
                        visible: Store.system.family === "arch"
                        title: i18n("Arch User Repository")
                        subtitle: i18n("Community packages. Every build is reviewed before it runs. Applies after a restart.")
                        active: Settings.aurEnabled
                        onRequested: active => Settings.aurEnabled = active
                    }
                }
                Rows {
                    step: 2
                    SectionRow {
                        title: i18n("Colors")
                        DropDown {
                            readonly property var keys: ["default", "light", "dark", "athena"]
                            model: [i18n("Follow System"), i18n("Light"), i18n("Dark"), i18n("Athena")]
                            currentIndex: Math.max(0, keys.indexOf(Settings.colorScheme))
                            Accessible.name: i18n("Colors")
                            onActivated: index => Settings.colorScheme = keys[index]
                        }
                    }
                    SwitchRow { title: i18n("Close the progress window when a change succeeds"); active: Settings.closeOnSuccess; onRequested: active => Settings.closeOnSuccess = active }
                    SwitchRow { title: i18n("Check for updates in the background"); subtitle: i18n("Get notified about pending updates while Athena is closed."); active: Settings.backgroundUpdates; onRequested: active => Settings.backgroundUpdates = active }
                    SwitchRow { title: i18n("Check for Athena releases"); subtitle: i18n("Show a banner when a new version of Athena is out."); active: Settings.checkReleases; onRequested: active => Settings.checkReleases = active }
                }
                Rows {
                    step: 3
                    Repeater {
                        model: [["Flatpak", "flatpak", root.flatpak], ["Snap", "snap", root.snap]]
                        SectionRow {
                            required property var modelData
                            readonly property string change: root.changes[modelData[1]] ?? ""
                            title: modelData[0]
                            subtitle: change === "install" ? i18n("Will be installed") : change === "remove" ? i18n("Will be removed") : modelData[2] ? i18n("Already set up") : i18n("Not used")
                            iconName: change === "install" ? "list-add" : change === "remove" ? "list-remove" : modelData[2] ? "checkmark" : "dialog-cancel"
                        }
                    }
                    SectionRow { title: i18n("Restart Athena"); subtitle: i18n("New sources are detected the next time Athena starts."); iconName: "view-refresh" }
                }
            }
        }

        WindowDrag { width: parent.width; height: Style.titleBar; window: scene.Window.window }
        FlatButton {
            anchors { left: parent.left; top: parent.top; margins: Kirigami.Units.largeSpacing; leftMargin: Style.leftControlsWidth + Kirigami.Units.largeSpacing }
            text: i18nc("@action:button", "Back")
            icon.name: "go-previous"
            visible: root.step > 0
            onClicked: root.previous()
        }
        FlatButton {
            anchors { right: parent.right; top: parent.top; margins: Kirigami.Units.largeSpacing; rightMargin: Style.controlsWidth + Kirigami.Units.largeSpacing }
            text: i18nc("@action:button", "Skip")
            visible: root.step === 0
            onClicked: root.close()
        }
        ColumnLayout {
            id: controls
            anchors { bottom: parent.bottom; bottomMargin: Kirigami.Units.gridUnit * 1.5; horizontalCenter: parent.horizontalCenter }
            spacing: Kirigami.Units.gridUnit
            AccentButton {
                id: forward
                text: root.step === 0 ? i18nc("@action:button", "Get Started") : root.last ? i18nc("@action:button", "Finish Setup") : i18nc("@action:button", "Continue")
                focus: true
                enabled: !Transactions.running
                onClicked: root.next()
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 9)
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.2
            }
            Row {
                spacing: Kirigami.Units.largeSpacing
                Layout.alignment: Qt.AlignHCenter
                Repeater {
                    model: root.steps.length
                    Rectangle {
                        required property int index
                        readonly property bool current: index === root.step
                        width: current ? 22 : 7
                        height: 7
                        radius: height / 2
                        color: current ? Kirigami.Theme.highlightColor : Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.2)
                        Behavior on width { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Style.normal } }
                    }
                }
            }
        }
    }
}
