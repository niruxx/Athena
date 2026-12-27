import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// A transaction from the first question to the result. It can be hidden while
// commands run: the status bar brings it back.
AppDialog {
    id: root

    readonly property int phase: Transactions.phase
    readonly property bool asking: phase === Transactions.News || phase === Transactions.Confirming
    readonly property bool logged: phase === Transactions.Running || (phase === Transactions.Finished && Transactions.log !== "")

    // Packages are listed. Commands and output are there for who asks, and for
    // changes that aren't about packages.
    readonly property bool listed: Transactions.changes.length > 0
    property bool details: false
    readonly property bool technical: details || !listed

    wide: 42
    tall: technical && (logged || phase === Transactions.Confirming) ? 30 : 0
    title: phase === Transactions.News ? i18n("Check Arch News Before Updating") : Transactions.title
    closePolicy: phase === Transactions.Running || phase === Transactions.Finished ? QQC2.Popup.CloseOnEscape : QQC2.Popup.NoAutoClose

    onPhaseChanged: {
        if (phase === Transactions.Preparing || phase === Transactions.Idle) {
            details = false;
        }
        if (phase === Transactions.Idle) {
            close();
        } else if (phase === Transactions.Finished) {
            closeButton.forceActiveFocus();
        }
    }
    onClosed: Transactions.close()

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        // Preparing
        RowLayout {
            visible: root.phase === Transactions.Preparing
            QQC2.BusyIndicator { running: parent.visible }
            QQC2.Label { text: Transactions.step; Layout.fillWidth: true }
        }

        // News
        QQC2.Label {
            visible: root.phase === Transactions.News
            text: Transactions.noticesError !== "" ? i18n("Arch news couldn't be checked. Try again later, or update anyway.\n\n%1", Transactions.noticesError)
                : i18n("Read these notices before a full system update:")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Repeater {
            model: root.phase === Transactions.News ? Transactions.notices : []
            QQC2.Label {
                required property string modelData
                text: "• " + modelData
                textFormat: Text.PlainText
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }

        // Confirming
        QQC2.Label {
            visible: root.phase === Transactions.Confirming && text !== ""
            text: Transactions.body
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Kirigami.InlineMessage {
            visible: root.phase === Transactions.Confirming && Transactions.fullUpgrade
            text: i18n("This updates every pacman package. Arch Linux doesn't support updating only some of them.")
            Layout.fillWidth: true
        }
        Kirigami.InlineMessage {
            visible: root.phase === Transactions.Confirming && Transactions.pendingUpdates > 0
            type: Kirigami.MessageType.Warning
            text: i18np("%1 system update is pending. Updating first avoids mixing old and new packages.", "%1 system updates are pending. Updating first avoids mixing old and new packages.", Transactions.pendingUpdates)
            Layout.fillWidth: true
        }
        Kirigami.InlineMessage {
            visible: root.phase === Transactions.Confirming && Transactions.aurNames.length > 0
            text: i18n("Afterwards you'll review the build files of these AUR packages: %1", Transactions.aurNames.join(", "))
            Layout.fillWidth: true
        }
        QQC2.Label {
            visible: root.phase === Transactions.Confirming
            text: i18n("You may be asked for your password.")
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
        }
        TextPane {
            visible: root.phase === Transactions.Confirming && root.technical
            text: [Transactions.plan, i18n("Commands:") + "\n" + Transactions.commands.join("\n")].filter(Boolean).join("\n\n")
            label: i18n("What will change")
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        // Running and finished
        Kirigami.InlineMessage {
            visible: root.phase === Transactions.Finished
            type: Transactions.ok ? Kirigami.MessageType.Positive : Transactions.stopped ? Kirigami.MessageType.Warning : Kirigami.MessageType.Error
            text: Transactions.ok ? i18n("Completed successfully")
                : Transactions.stopped ? i18n("Stopped after the running step, as you asked. Steps that had already finished stay applied.")
                : Transactions.message || (root.technical ? i18n("Failed. See the output below.") : i18n("Failed. Show Details has the output."))
            Layout.fillWidth: true
        }
        QQC2.Label {
            visible: root.phase === Transactions.Running
            text: Transactions.stopping ? i18n("Stopping after this step: %1", Transactions.step) : Transactions.step
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        QQC2.ProgressBar {
            visible: root.phase === Transactions.Running
            indeterminate: Transactions.fraction < 0
            value: Math.max(0, Transactions.fraction)
            Layout.fillWidth: true
        }
        ChangeList {
            visible: root.listed && !root.technical && (root.phase === Transactions.Confirming || root.phase === Transactions.Running || root.phase === Transactions.Finished)
            changes: Transactions.changes
            done: root.phase === Transactions.Finished && Transactions.ok
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        TextPane {
            id: output
            visible: root.logged && root.technical
            label: i18n("Output")
            Layout.fillWidth: true
            Layout.fillHeight: true
            Component.onCompleted: text = Transactions.log
            Connections {
                target: Transactions
                function onLogCleared() { output.area.clear(); }
                function onLogAppended(line) {
                    const bar = output.QQC2.ScrollBar.vertical;
                    // Follow, unless the user scrolled up to read.
                    const follow = bar.position + bar.size > 0.98 || bar.size >= 1;
                    output.area.insert(output.area.length, line + "\n");
                    if (follow) {
                        output.area.cursorPosition = output.area.length;
                    }
                }
            }
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            visible: root.listed && (root.phase === Transactions.Confirming || root.logged)
            text: root.details ? i18nc("@action:button", "Hide Details") : i18nc("@action:button", "Show Details")
            icon.name: "dialog-scripts"
            onClicked: root.details = !root.details
        }
        AccentButton {
            visible: root.phase === Transactions.News && Transactions.notices.length > 0
            text: i18nc("@action:button", "Read First")
            icon.name: "news-subscribe"
            onClicked: {
                Transactions.cancel();
                Nav.open("news");
            }
        }
        QQC2.Button {
            visible: root.phase === Transactions.News
            text: i18nc("@action:button", "Update Anyway")
            icon.name: "data-warning"
            onClicked: Transactions.ignoreNews()
        }
        AccentButton {
            visible: root.phase === Transactions.Confirming
            text: Transactions.verb
            icon.name: Transactions.destructive ? "edit-delete" : "dialog-ok-apply"
            filled: !Transactions.destructive
            onVisibleChanged: if (visible) forceActiveFocus()
            onClicked: Transactions.confirm()
        }
        QQC2.Button {
            visible: root.asking || root.phase === Transactions.Preparing
            text: i18nc("@action:button", "Cancel")
            icon.name: "dialog-cancel"
            onClicked: Transactions.cancel()
        }
        QQC2.Button {
            // Killing a package manager halfway can break the system, so the
            // running command always finishes.
            visible: root.phase === Transactions.Running && Transactions.severalSteps
            text: i18nc("@action:button", "Stop After This Step")
            icon.name: "process-stop"
            enabled: !Transactions.stopping
            onClicked: Transactions.stopAfterStep()
        }
        QQC2.Button {
            visible: root.phase === Transactions.Finished && Transactions.log !== "" && root.technical
            text: i18nc("@action:button", "Copy Output")
            icon.name: "edit-copy"
            onClicked: Store.copy(Transactions.log)
        }
        QQC2.Button {
            id: closeButton
            visible: root.phase === Transactions.Running || root.phase === Transactions.Finished
            text: root.phase === Transactions.Running ? i18nc("@action:button", "Hide") : i18nc("@action:button", "Close")
            icon.name: root.phase === Transactions.Running ? "window-minimize" : "dialog-close"
            onClicked: root.close()
        }
    }
}
