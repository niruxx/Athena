import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import io.github.niruxx.athena

AppDialog {
    id: root

    property string name
    property bool aur: false

    wide: 50
    tall: 40
    title: i18nc("@title:window", "Build Files of %1", name)
    closeButton: true
    Component.onCompleted: files.load("build_files", {name: name, aur: aur})

    Request { id: files }
    contentItem: ColumnLayout {
        LoadingState {
            visible: files.loading
            text: i18n("Fetching build files without running them…")
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        EmptyState {
            visible: files.error !== ""
            iconName: "data-error"
            text: i18n("Could Not Fetch Build Files")
            explanation: files.error
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        QQC2.ComboBox {
            id: picker
            visible: files.loaded && files.error === ""
            model: Array.from(files.value ?? []).map(file => file.name)
            Accessible.name: i18n("File")
            Layout.fillWidth: true
        }
        TextPane {
            label: i18n("File contents")
            visible: picker.visible
            wrap: false
            text: files.value?.[Math.max(0, picker.currentIndex)]?.text ?? ""
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
