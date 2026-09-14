// Night light toggle: state and actions live in ShellState (zere-night script).
import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 28
    implicitHeight: 28
    opacity: area.containsMouse ? 1.0 : 0.75
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    Text {
        anchors.centerIn: parent
        // MDI weather-night
        text: String.fromCodePoint(0xF186)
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
        onClicked: ShellState.nightToggle()
    }
}
