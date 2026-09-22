// Row card used by the settings pages (hyprmod-style): rounded translucent
// background, title (and optional subtitle) on the left, the control on the right.
import QtQuick
import "../theme"

Rectangle {
    id: root

    property string label: ""
    property string hint: ""
    property bool hovered: false
    // Control goes here, right aligned.
    default property alias control: slot.data

    width: parent ? parent.width : 400
    implicitHeight: hint === "" ? 48 : 58
    radius: Theme.radiusMedium
    color: Qt.alpha(Theme.fg, hovered ? 0.10 : 0.06)

    Behavior on color {
        ColorAnimation {
            duration: Theme.animFast
        }
    }

    HoverHandler {
        onHoveredChanged: root.hovered = hovered
    }

    Column {
        anchors.left: parent.left
        anchors.leftMargin: Theme.spaceMd
        anchors.right: slot.left
        anchors.rightMargin: Theme.spaceMd
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fg
        }
        Text {
            visible: root.hint !== ""
            width: parent.width
            elide: Text.ElideRight
            text: root.hint
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }
    }

    Item {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceMd
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
