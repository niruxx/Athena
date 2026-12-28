import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

QQC2.TextField {
    id: root

    leftPadding: Kirigami.Units.largeSpacing * 1.25
    rightPadding: leftPadding
    background: FieldFrame { active: root.activeFocus }
}
