import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// Native packages have no application catalog until the distribution's
// AppStream data is installed.
EmptyState {
    readonly property string packageName: ({arch: "archlinux-appstream-data", fedora: "appstream-data", debian: "appstream"})[Store.system.family] ?? ""
    readonly property var nativeSource: Array.from(Store.sources).find(source => source.native)

    iconName: "view-catalog"
    text: i18n("No application catalog")
    explanation: Store.problems.catalog || i18n("Install your distribution's catalog data to browse applications. Searching packages works without it.")
    action: Kirigami.Action {
        enabled: packageName !== "" && nativeSource !== undefined
        text: i18nc("@action:button", "Install Catalog Support…")
        icon.name: "download"
        onTriggered: Transactions.perform("install", [{source: nativeSource.source, sourceKey: nativeSource.key, name: packageName}])
    }
}
