pragma Singleton
import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The sizes Athena adds to Kirigami's. Colors always come from Kirigami.Theme.
QtObject {
    readonly property int radius: 4
    readonly property real pageMargin: Kirigami.Units.largeSpacing * 1.5
    readonly property real rowHeight: Math.round(Kirigami.Units.gridUnit * (Settings.compactRows ? 1.6 : 2.2))
    readonly property int rowIcon: Settings.compactRows ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
    readonly property real sidebarWidth: Kirigami.Units.gridUnit * 13
    readonly property real sidebarCollapsedWidth: Kirigami.Units.gridUnit * 2.6
    readonly property real inspectorWidth: Kirigami.Units.gridUnit * 17
    // Long lines are hard to read: settings-like pages stop growing here,
    // and stay in the middle.
    readonly property real readableWidth: Kirigami.Units.gridUnit * 64
}
