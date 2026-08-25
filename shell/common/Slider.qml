// Simple 0-to-1 slider. Emits `moved` when the user drags it.
import QtQuick
import "../theme"

Item {
    id: root

    property real value: 0
    signal moved(real value)

    implicitWidth: 200
    implicitHeight: 24

    readonly property real clamped: Math.max(0, Math.min(1, value))

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8
        radius: 4
        color: Theme.surfaceVariant

        Rectangle {
            width: knob.x + knob.width / 2
            height: parent.height
            radius: 4
            color: Theme.primary
        }
    }

    Rectangle {
        id: knob
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        radius: 8
        color: Theme.primary
        x: (root.width - width) * root.clamped
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        function update(mx) {
            const v = (mx - knob.width / 2) / (root.width - knob.width);
            root.moved(Math.max(0, Math.min(1, v)));
        }

        onPressed: mouse => update(mouse.x)
        onPositionChanged: mouse => {
            if (pressed)
                update(mouse.x);
        }
    }
}
