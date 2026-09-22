// Settings row: a label and a one-line text field. Emits `committed` when
// editing finishes (Enter or focus lost).
import QtQuick
import "../theme"

SettingsRow {
    id: root

    property string text: ""
    property string placeholder: ""
    // Secret fields (API keys) show dots and are cleared after committing.
    property bool secret: false
    signal committed(string value)

    Rectangle {
        width: 240
        height: 32
        radius: Theme.radiusSmall
        color: Qt.alpha(Theme.fg, 0.08)
        border.width: input.activeFocus ? 1 : 0
        border.color: Theme.primary

        TextInput {
            id: input
            echoMode: root.secret ? TextInput.Password : TextInput.Normal
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceMd
            anchors.rightMargin: Theme.spaceMd
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fg
            selectionColor: Theme.primary
            selectedTextColor: Theme.primaryText
            onEditingFinished: {
                root.committed(text);
                if (root.secret)
                    text = "";
            }
        }

        Text {
            anchors.fill: input
            verticalAlignment: Text.AlignVCenter
            visible: input.text === "" && !input.activeFocus
            text: root.placeholder
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fgVariant
        }
    }

    // Keep the field in sync with external changes (but never while typing).
    Connections {
        target: root
        function onTextChanged() {
            if (!input.activeFocus)
                input.text = root.text;
        }
    }

    Component.onCompleted: input.text = root.text
}
