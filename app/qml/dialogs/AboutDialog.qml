import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    wide: 26
    title: i18nc("@title:window", "About Athena")
    closeButton: true
    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        Image {
            source: "qrc:/athena/io.github.niruxx.Athena.svg"
            sourceSize: Qt.size(Kirigami.Units.iconSizes.enormous, Kirigami.Units.iconSizes.enormous)
            Accessible.ignored: true
            Layout.alignment: Qt.AlignHCenter
        }
        Kirigami.Heading { text: "Athena " + (Store.system.version ?? ""); level: 2; Layout.alignment: Qt.AlignHCenter }
        QQC2.Label {
            text: i18n("Every package manager on your system, in one place")
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        QQC2.Label { text: i18n("Free software under the GNU GPL, version 3 or later"); color: Kirigami.Theme.disabledTextColor; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; Layout.fillWidth: true }
        Kirigami.UrlButton { url: "https://github.com/niruxx/Athena"; Layout.alignment: Qt.AlignHCenter }
    }
}
