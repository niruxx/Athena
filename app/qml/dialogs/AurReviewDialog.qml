import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Every build file of every AUR package, dependencies included, has to be
// marked as reviewed before anything builds. No setting skips this.
AppDialog {
    id: root

    property var names: []
    // [{base, name, text, previous, dependency, reviewed}]
    property var files: []
    property int current: 0
    property bool approved: false
    readonly property int reviewedCount: files.filter(file => file.reviewed).length
    readonly property bool complete: files.length > 0 && reviewedCount === files.length

    function show(index: int) {
        current = index;
        editor.text = files[index].text;
        check.restart();
    }
    function change(index: int, values: var) {
        files = files.map((file, i) => i === index ? Object.assign({}, file, values) : file);
    }

    wide: 54
    tall: 46
    title: i18nc("@title:window", "Review AUR Build Files")
    closePolicy: approve.loading ? QQC2.Popup.NoAutoClose : QQC2.Popup.CloseOnEscape
    Component.onCompleted: tools.load("aur_ready")
    onClosed: if (!approved) Transactions.reviewAbandoned()

    Request {
        id: tools
        onDone: ready => {
            if (ready) {
                prepare.load("aur_prepare", {names: root.names});
            }
        }
    }
    Request {
        id: prepare
        onDone: plan => {
            root.files = Array.from(plan.files).map(file => Object.assign({reviewed: false}, file));
            if (root.files.length > 0) {
                root.show(0);
            }
        }
    }
    Request { id: checked }
    Request {
        id: approve
        onDone: plan => {
            root.approved = true;
            root.close();
            Transactions.buildReviewed(plan);
        }
    }
    Timer {
        id: check
        interval: 200
        onTriggered: {
            const file = root.files[root.current];
            checked.load("aur_check", file.previous === null || file.previous === undefined ? {text: file.text} : {text: file.text, previous: file.previous});
        }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        LoadingState {
            visible: (tools.loading || prepare.loading) && root.files.length === 0
            text: i18n("Fetching build files and resolving AUR dependencies…")
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        EmptyState {
            visible: tools.loaded && tools.value === false
            iconName: "run-build"
            text: i18n("AUR Build Tools Required")
            explanation: i18n("Install base-devel and git, then try again.")
            action: Kirigami.Action {
                text: i18nc("@action:button", "Install Build Tools…")
                icon.name: "download"
                onTriggered: {
                    const source = Store.sourceIndex("pacman");
                    root.close();
                    Transactions.perform("install", ["base-devel", "git"].map(name => ({source: source, sourceKey: "pacman", name: name})));
                }
            }
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        EmptyState {
            visible: prepare.error !== ""
            iconName: "data-error"
            text: i18n("Could Not Prepare the Build")
            explanation: prepare.error
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        QQC2.Label {
            visible: root.files.length > 0
            text: i18n("Review every file, including dependencies. Your edits only affect this build. Build scripts run as your user; installing asks for authorization.")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        RowLayout {
            visible: root.files.length > 0
            QQC2.ComboBox {
                model: root.files.map(file => i18nc("package / file", "%1 / %2", file.base, file.name) + (file.dependency ? " " + i18n("(dependency)") : "") + (file.reviewed ? " ✓" : ""))
                currentIndex: root.current
                enabled: !approve.loading
                Accessible.name: i18n("File")
                onActivated: index => root.show(index)
                Layout.fillWidth: true
            }
            QQC2.Label { text: i18n("%1 of %2 files reviewed", root.reviewedCount, root.files.length) }
        }
        QQC2.SplitView {
            visible: root.files.length > 0
            orientation: Qt.Vertical
            Layout.fillWidth: true
            Layout.fillHeight: true

            TextPane {
                id: editor
                readOnly: approve.loading
                wrap: false
                label: i18n("File contents")
                QQC2.SplitView.fillHeight: true
                area.onTextChanged: {
                    const file = root.files[root.current];
                    if (file && file.text !== text) {
                        // An edited file is a new file: review it again.
                        root.change(root.current, {text: text, reviewed: false});
                        check.restart();
                    }
                }
            }
            ColumnLayout {
                QQC2.SplitView.preferredHeight: Kirigami.Units.gridUnit * 14
                QQC2.SplitView.minimumHeight: Kirigami.Units.gridUnit * 6
                Kirigami.InlineMessage {
                    visible: checked.loaded
                    readonly property var risks: checked.value?.risks ?? []
                    type: risks.length > 0 ? Kirigami.MessageType.Warning : Kirigami.MessageType.Information
                    text: risks.length > 0 ? i18n("Review these lines carefully:") + "\n" + Array.from(risks).slice(0, 6).join("\n") + (risks.length > 6 ? "\n…" : "")
                        : i18n("No known risk patterns found. This does not establish that the script is safe.")
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true
                }
                QQC2.Label { text: i18n("Changes from the last approved copy"); font.weight: Font.DemiBold }
                TextPane {
                    label: i18n("Changes since the last approval")
                    text: checked.value?.diff ?? i18n("No previously approved copy. Review the complete file above.")
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }
        }
        Kirigami.InlineMessage {
            visible: approve.error !== ""
            type: Kirigami.MessageType.Error
            text: approve.error
            Layout.fillWidth: true
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            visible: root.files.length > 0
            text: root.files[root.current]?.reviewed ? i18nc("@action:button", "Reviewed") : i18nc("@action:button", "Mark This File Reviewed")
            icon.name: "checkmark"
            enabled: !approve.loading && !(root.files[root.current]?.reviewed ?? true)
            onClicked: {
                root.change(root.current, {reviewed: true});
                const next = root.files.findIndex(file => !file.reviewed);
                if (next >= 0) {
                    root.show(next);
                }
            }
        }
        AccentButton {
            visible: root.files.length > 0
            text: i18nc("@action:button", "Approve and Build")
            icon.name: "run-build"
            enabled: root.complete && !approve.loading
            onClicked: approve.load("aur_approve", {token: prepare.value.token, files: root.files.map(file => ({text: file.text, reviewed: file.reviewed}))})
        }
        QQC2.Button {
            text: i18nc("@action:button", "Cancel")
            icon.name: "dialog-cancel"
            enabled: !approve.loading
            onClicked: root.close()
        }
    }
}
