// VPN indicator for NetworkManager connections of type vpn / wireguard.
// Invisible when none is active (Tailscale has its own indicator).
import QtQuick
import Quickshell.Io
import "../theme"
import "../services"

Item {
    id: root

    property string name: ""
    visible: ShellState.showVpn && name !== ""
    implicitWidth: visible ? 28 : 0
    implicitHeight: 28

    Process {
        id: probe
        command: ["sh", "-c", "nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2==\"vpn\"||$2==\"wireguard\"{print $1; exit}'"]
        stdout: StdioCollector {
            onStreamFinished: root.name = this.text.trim()
        }
    }

    Timer {
        interval: 10000
        running: ShellState.showVpn
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!probe.running)
            probe.running = true
    }

    BarText {
        anchors.centerIn: parent
        text: String.fromCodePoint(0xF0483)   // shield-lock
        font.pixelSize: Theme.barFontIcon
        color: Theme.primary
    }
}
