import QtQuick
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

Kirigami.SearchField {
    id: root

    background: FieldFrame { active: root.activeFocus }
}
