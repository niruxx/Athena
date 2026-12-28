import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.ToolBar {
    id: root

    // What the open page has to say, instead of the totals.
    property string pageStatus
    signal transactionClicked()

    readonly property var problems: Object.entries(Store.problems)
    readonly property bool loading: Store.catalogLoading || Store.installedLoading || Store.updatesLoading || Store.searching || Store.catalogStateLoading

    position: QQC2.ToolBar.Footer
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: Kirigami.Units.smallSpacing
    background: Rectangle {
        bottomLeftRadius: Style.windowRadius
        bottomRightRadius: Style.windowRadius
        color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.035)
        Rectangle { width: parent.width; height: 1; color: Style.mix(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.1) }
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            source: "documentinfo"
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
            Layout.leftMargin: Kirigami.Units.smallSpacing
        }
        QQC2.Label {
            text: root.pageStatus || i18nc("applications | updates", "%1  |  %2",
                Store.catalogLoading ? i18n("Loading the catalog…") : i18np("%1 application", "%1 applications", Store.catalog.count),
                Store.updatesLoading && Store.updates.count === 0 ? i18n("Checking for updates…")
                    : Store.updates.count === 0 ? i18n("Up to date") : i18np("%1 update available", "%1 updates available", Store.updates.count))
            elide: Text.ElideRight
            Accessible.role: Accessible.StatusBar
            Accessible.name: text
            Layout.fillWidth: true
        }
        FlatButton {
            visible: root.problems.length > 0
            text: i18np("%1 problem", "%1 problems", root.problems.length)
            icon.name: "data-warning"
            onClicked: Nav.dialog("MessageDialog", {
                title: i18n("Some information couldn't be loaded"),
                text: root.problems.map(([key, error]) => {
                    const [what, source] = key.split("|");
                    return (source === undefined ? "" : Store.sourceLabel(Number(source)) + ": ") + error;
                }).join("\n\n")
            })
        }
        FlatButton {
            visible: Transactions.phase !== Transactions.Idle
            text: {
                switch (Transactions.phase) {
                case Transactions.Running:
                    return Transactions.fraction >= 0
                        ? i18nc("step, percent", "%1 (%2%)", Transactions.step, Math.round(Transactions.fraction * 100)) : Transactions.step;
                case Transactions.Finished:
                    return Transactions.ok ? i18n("Completed: %1", Transactions.title) : Transactions.stopped ? i18n("Stopped: %1", Transactions.title) : i18n("Failed: %1", Transactions.title);
                default:
                    return Transactions.phase === Transactions.Preparing ? Transactions.step : i18n("Waiting for you: %1", Transactions.title);
                }
            }
            icon.name: Transactions.phase !== Transactions.Finished ? "" : Transactions.ok ? "data-success" : "data-error"
            onClicked: root.transactionClicked()
            Layout.maximumWidth: root.width * 0.5
        }
        ProgressLine {
            visible: Transactions.running
            indeterminate: Transactions.fraction < 0
            value: Math.max(0, Transactions.fraction)
            Layout.preferredWidth: Kirigami.Units.gridUnit * 7
        }
        RowLayout {
            visible: Transactions.phase === Transactions.Idle
            spacing: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            QQC2.Label { text: root.loading ? i18n("Loading…") : i18n("Ready") }
            QQC2.BusyIndicator {
                visible: root.loading
                running: visible
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }
            Kirigami.Icon {
                visible: !root.loading
                source: "checkmark"
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }
        }
    }
}
