// One settings row: label on the left and a switch on the right.
// (textOn / textOff are kept for old callers and ignored.)
import QtQuick
import "../common"
import "../theme"

SettingsRow {
    id: root

    property bool checked: false
    property string textOn: "On"
    property string textOff: "Off"
    signal toggled(bool value)

    MouseArea {
        parent: root
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }

    Rectangle {
        id: track
        width: 42
        height: 24
        radius: 12
        color: root.checked ? Theme.primary : Qt.alpha(Theme.fg, 0.22)

        Behavior on color {
            ColorAnimation {
                duration: Theme.animFast
            }
        }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            y: 3
            x: root.checked ? parent.width - width - 3 : 3
            color: root.checked ? Theme.primaryText : Theme.fg

            Behavior on x {
                NumberAnimation {
                    duration: Theme.animFast
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
