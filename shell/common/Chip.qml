// Button with icon and text. `active` highlights it (toggle).
import QtQuick
import "../theme"

Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property bool active: false
    signal clicked

    implicitWidth: row.implicitWidth + Theme.spaceMd * 2
    implicitHeight: 40
    radius: Theme.radiusMedium
    color: active ? Theme.selectFill : (area.containsMouse ? Theme.hover : Theme.surfaceVariant)
    border.width: active ? 1 : 0
    border.color: Theme.selectBorder

    scale: area.pressed ? 0.95 : 1.0

    Behavior on color {
        ColorAnimation {
            duration: Theme.animFast
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.spaceSm

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            text: root.icon
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontIcon
            color: root.active ? Theme.selectText : Theme.fg
            Behavior on color {
                ColorAnimation {
                    duration: Theme.animFast
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label !== ""
            text: root.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: root.active ? Theme.selectText : Theme.fg
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
