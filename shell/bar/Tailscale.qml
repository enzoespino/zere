// Tailscale indicator. Invisible if the `tailscale` binary is not installed.
// Dimmed when the backend is stopped. Click opens the Tailscale dropdown.
import QtQuick
import Quickshell.Io
import "../theme"
import "../services"

Item {
    id: root

    property bool installed: false
    property bool up: false

    visible: installed
    implicitWidth: installed ? 28 : 0
    implicitHeight: 28
    // Minimal hover: slightly dimmed at rest, fully opaque under the pointer.
    opacity: area.containsMouse ? 1.0 : 0.75
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    Process {
        id: probe
        command: ["sh", "-c", "command -v tailscale"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.installed = text.trim() !== "";
                if (root.installed)
                    root.poll();
            }
        }
    }

    Process {
        id: status
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.up = JSON.parse(text).BackendState === "Running";
                } catch (e) {
                    root.up = false;
                }
            }
        }
        onExited: (code, st) => {
            if (code !== 0)
                root.up = false;
        }
    }

    function poll() {
        if (!status.running)
            status.running = true;
    }

    Timer {
        interval: 10000
        running: root.installed
        repeat: true
        onTriggered: root.poll()
    }

    Text {
        anchors.centerIn: parent
        text: String.fromCodePoint(0xF0582) // vpn
        font.family: Theme.fontFamily
        font.weight: Theme.barWeight
        font.pixelSize: Theme.barFontIcon
        color: root.up ? Theme.primary : Theme.barText
        opacity: root.up ? 1.0 : 0.45
        style: Text.Outline
        styleColor: Theme.barTextOutline
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleDropdown("tailscale", root.mapToItem(null, root.width / 2, 0).x + Theme.barMarginSide)
    }
}
