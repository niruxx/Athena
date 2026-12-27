import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

// An icon-only button. Its text is the tooltip and the accessible name.
QQC2.ToolButton {
    display: QQC2.AbstractButton.IconOnly
    Accessible.name: text
    QQC2.ToolTip.text: text
    QQC2.ToolTip.visible: hovered || visualFocus
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
}
