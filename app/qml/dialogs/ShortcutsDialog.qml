import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    wide: 28
    title: i18nc("@title:window", "Keyboard Shortcuts")
    closeButton: true
    contentItem: Section {
        Repeater {
            model: [
                ["Ctrl+F", i18n("Find on this page")], ["Ctrl+R, F5", i18n("Reload")], ["Alt+1 … Alt+6", i18n("Go to Home, Discover, Search, Installed, Updates, History")],
                [i18nc("key", "Space"), i18n("Select the current package")], [i18nc("key", "Enter"), i18n("Open the current package")], ["Ctrl+A", i18n("Select all in a table")], ["Ctrl+Shift+A", i18n("Clear all selected")],
                [i18nc("key", "Escape"), i18n("Go back")], ["Ctrl+,", i18n("Preferences")], ["Ctrl+?", i18n("Keyboard shortcuts")], ["Ctrl+W", i18n("Close the window")], ["Ctrl+Q", i18n("Quit")]
            ]
            SectionRow {
                id: row
                required property var modelData
                title: modelData[1]
                QQC2.Label { text: row.modelData[0]; font: Store.fixedFont(); color: Kirigami.Theme.disabledTextColor }
            }
        }
    }
}
