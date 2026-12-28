pragma Singleton
import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

// The sizes Athena adds to Kirigami's. Colors always come from Kirigami.Theme.
QtObject {
    // Rows and menu entries, controls, and then frames and dialogs.
    readonly property int radiusSmall: 6
    readonly property int radius: 8
    readonly property int radiusLarge: 12
    readonly property real control: Math.round(Kirigami.Units.gridUnit * 1.9)
    readonly property real titleBar: Math.round(Kirigami.Units.gridUnit * 2.7)
    // The main window sets these: its corners, and the room its buttons take.
    property real windowRadius: 0
    property real controlsWidth: 0
    property real leftControlsWidth: 0
    readonly property real pageMargin: Kirigami.Units.largeSpacing * 1.5
    readonly property real rowHeight: Math.round(Kirigami.Units.gridUnit * (Settings.compactRows ? 1.6 : 2.2))
    // An application's tile: a name and two lines of summary, above a button.
    readonly property real tilePadding: Kirigami.Units.largeSpacing * 1.5
    readonly property real tileHeight: Math.ceil(tilePadding * 2 + Kirigami.Units.smallSpacing
        + Math.max(Kirigami.Units.iconSizes.large, Math.ceil(metrics.height) * 3)
        + Math.max(control, Math.ceil(metrics.height) + Kirigami.Units.smallSpacing * 2))
    readonly property FontMetrics metrics: FontMetrics { font: Kirigami.Theme.defaultFont }
    readonly property int rowIcon: Settings.compactRows ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
    readonly property real sidebarWidth: Kirigami.Units.gridUnit * 13
    readonly property real sidebarCollapsedWidth: sidebarMargin * 2 + Kirigami.Units.largeSpacing * 2 + sidebarIcon
    readonly property real sidebarMargin: Kirigami.Units.smallSpacing * 1.5
    readonly property real sidebarIcon: Kirigami.Units.iconSizes.smallMedium * 0.9
    readonly property real inspectorWidth: Kirigami.Units.gridUnit * 17
    // Long lines are hard to read: settings-like pages stop growing here,
    // and stay in the middle.
    readonly property real readableWidth: Kirigami.Units.gridUnit * 64

    // The small font, heavier.
    readonly property font smallStrong: {
        const small = Kirigami.Theme.smallFont;
        const size = small.pointSize > 0 ? {pointSize: small.pointSize} : {pixelSize: small.pixelSize};
        return Qt.font(Object.assign({family: small.family, weight: Font.DemiBold}, size));
    }

    // From Kirigami's, so they follow the desktop's animation speed.
    readonly property int fast: Math.round(Kirigami.Units.longDuration * 0.75)
    readonly property int normal: Math.round(Kirigami.Units.longDuration * 1.3)
    readonly property int slow: Math.round(Kirigami.Units.longDuration * 1.9)
    // Off when the desktop's animations are.
    readonly property bool animated: Kirigami.Units.longDuration > 1

    // `amount` of `b` in `a`: borders and hovered surfaces are the background
    // with a little of the text's color.
    function mix(a: color, b: color, amount: real): color {
        return Kirigami.ColorUtils.linearInterpolation(a, b, amount);
    }
}
