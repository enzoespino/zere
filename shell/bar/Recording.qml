// Screen recording indicator: a pulsing red dot and "REC", visible only while
// wf-recorder is running. Click stops the recording (the zere-record script
// toggles). `active` lets the bar treat it as an "extra shown only when active".
import QtQuick
import Quickshell.Io
import "../theme"

Item {
    id: root

    property bool active: false

    visible: active
    implicitWidth: active ? row.implicitWidth + Theme.spaceMd * 2 : 0
    implicitHeight: 28
    // Minimal hover: slightly dimmed at rest, fully opaque under the pointer.
    opacity: area.containsMouse ? 1.0 : 0.75
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    // Poll: pgrep exits 0 while wf-recorder is running.
    Process {
        id: probe
        command: ["pgrep", "-x", "wf-recorder"]
        onExited: (code, status) => root.active = (code === 0)
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!probe.running)
                probe.running = true;
        }
    }

    Process {
        id: stopper
        command: ["sh", "-c", "\"$HOME/.config/hypr/scripts/zere-record\" region"]
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.spaceSm

        Rectangle {
            id: dot
            anchors.verticalCenter: parent.verticalCenter
            width: 10
            height: 10
            radius: 5
            color: "#ff3b30"

            SequentialAnimation on opacity {
                running: root.active
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0.35
                    duration: 700
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1.0
                    duration: 700
                    easing.type: Easing.InOutSine
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "REC"
            font.family: Theme.fontFamily
            font.weight: Theme.barWeight
            font.pixelSize: Theme.barFontSmall
            color: Theme.barText
            style: Text.Outline
            styleColor: Theme.barTextOutline
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (!stopper.running)
                stopper.running = true;
        }
    }
}
