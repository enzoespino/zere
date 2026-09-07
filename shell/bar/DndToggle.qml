// Do Not Disturb toggle: bell icon, click to silence notification popups.
import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 28
    implicitHeight: 28
    // Minimal hover: slightly dimmed at rest, fully opaque under the pointer.
    opacity: area.containsMouse ? 1.0 : 0.75
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    Text {
        anchors.centerIn: parent
        text: ShellState.dnd ? Theme.icons.bellOff : Theme.icons.bell
        font.family: Theme.fontFamily
        font.weight: Theme.barWeight
        font.pixelSize: Theme.barFontIcon
        color: Theme.barText
        style: Text.Outline
        styleColor: Theme.barTextOutline
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.setDnd(!ShellState.dnd)
    }
}
