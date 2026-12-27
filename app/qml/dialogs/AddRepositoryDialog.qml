import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import io.github.niruxx.athena

AppDialog {
    id: root

    property int source
    property var done
    property var values: ({})
    readonly property bool complete: Array.from(fields.value ?? []).every(field => !field.required || (values[field.key] ?? "").trim() !== "")

    title: i18nc("@title:window", "Add a %1 Repository", Store.sourceLabel(source))
    Component.onCompleted: fields.load("repository_fields", {source: source})

    Request { id: fields }
    Request {
        id: add
        onDone: {
            Store.toast(i18n("Repository added"));
            root.done();
            root.close();
        }
    }
    contentItem: ColumnLayout {
        Kirigami.InlineMessage {
            visible: add.error !== ""
            type: Kirigami.MessageType.Error
            text: i18n("Couldn't add it: %1", add.error)
            Layout.fillWidth: true
        }
        Kirigami.FormLayout {
            enabled: !add.loading
            Layout.fillWidth: true
            Repeater {
                model: fields.value ?? []
                QQC2.TextField {
                    required property var modelData
                    required property int index
                    focus: index === 0
                    placeholderText: modelData.placeholder
                    Kirigami.FormData.label: modelData.label
                    Accessible.name: modelData.label
                    onTextEdited: root.values = Object.assign({}, root.values, {[modelData.key]: text})
                    Layout.fillWidth: true
                }
            }
        }
        QQC2.Label {
            text: i18n("Only add repositories you trust: their packages run with full access to your system.")
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
    footer: DialogButtons {
        QQC2.Button {
            text: i18nc("@action:button", "Add")
            icon.name: "list-add"
            enabled: root.complete && !add.loading
            onClicked: add.load("repository_add", {source: root.source, values: root.values})
        }
        QQC2.Button {
            text: i18nc("@action:button", "Cancel")
            icon.name: "dialog-cancel"
            onClicked: root.close()
        }
    }
}
