// Settings row: a label, an integer slider and its current value.
import QtQuick
import "../common"
import "../theme"

SettingsRow {
    id: root

    property int from: 0
    property int to: 10
    property int value: 0
    signal changed(int value)

    Row {
        spacing: Theme.spaceMd

        Slider {
            anchors.verticalCenter: parent.verticalCenter
            width: 170
            value: (root.value - root.from) / Math.max(1, root.to - root.from)
            onMoved: v => root.changed(Math.round(root.from + v * (root.to - root.from)))
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            horizontalAlignment: Text.AlignRight
            text: root.value
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fgVariant
        }
    }
}
