import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import io.github.niruxx.athena

AppDialog {
    id: root

    wide: 46
    tall: 36
    title: i18nc("@title:window", "Mirror Ranking Preview")
    Component.onCompleted: ranking.load("rank_mirrors")

    Request { id: ranking }
    contentItem: ColumnLayout {
        LoadingState {
            visible: ranking.loading
            text: i18n("Ranking mirrors…")
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        EmptyState {
            visible: ranking.error !== ""
            iconName: "data-error"
            text: i18n("Could Not Rank Mirrors")
            explanation: ranking.error
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        TextPane {
            label: i18n("Mirror list")
            visible: ranking.loaded && ranking.error === ""
            text: ranking.value?.preview ?? ""
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            text: i18nc("@action:button", "Save Mirror List…")
            icon.name: "document-save"
            enabled: ranking.loaded && ranking.error === "" && !Transactions.running
            onClicked: {
                const plan = ranking.value;
                root.close();
                Transactions.runPlan(plan, i18n("Save the ranked mirrors?"), i18n("The existing mirror list is backed up first."));
            }
        }
        QQC2.Button {
            text: i18nc("@action:button", "Close")
            icon.name: "dialog-close"
            onClicked: root.close()
        }
    }
}
