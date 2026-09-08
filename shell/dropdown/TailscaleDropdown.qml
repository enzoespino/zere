// Tailscale dropdown: status, own IP, connect/disconnect and the peer list.
// Click a peer to copy its IP. Loaded by the dropdown host under the bar.
import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../theme"

Item {
    id: root

    implicitWidth: 320
    implicitHeight: col.implicitHeight + Theme.spaceMd * 2

    property string backend: "Unknown"
    property string selfIp: ""
    property string selfName: ""
    property var peers: []
    property bool failed: false
    readonly property bool up: backend === "Running"

    function refresh() {
        if (!status.running)
            status.running = true;
    }

    function parse(txt) {
        try {
            const d = JSON.parse(txt);
            backend = d.BackendState || "Unknown";
            const ips = d.Self && d.Self.TailscaleIPs ? d.Self.TailscaleIPs : [];
            selfIp = ips.length > 0 ? ips[0] : "";
            selfName = d.Self && d.Self.HostName ? d.Self.HostName : "";
            const list = [];
            const peerMap = d.Peer || {};
            for (const k in peerMap) {
                const p = peerMap[k];
                list.push({
                    name: p.HostName || "?",
                    online: p.Online === true,
                    ip: p.TailscaleIPs && p.TailscaleIPs.length > 0 ? p.TailscaleIPs[0] : ""
                });
            }
            list.sort((a, b) => (b.online - a.online) || a.name.localeCompare(b.name));
            peers = list;
        } catch (e) {
            backend = "Unknown";
            peers = [];
        }
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: status
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    // `tailscale up|down` normally needs root; after
    // `sudo tailscale set --operator=$USER` it works as a normal user.
    Process {
        id: toggler
        command: ["tailscale", root.up ? "down" : "up"]
        onExited: (code, st) => {
            root.failed = code !== 0;
            root.refresh();
        }
    }

    Process {
        id: copier
        property string value: ""
        command: ["wl-copy", value]
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.spaceMd
        spacing: Theme.spaceSm

        Text {
            text: "Tailscale"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.up ? (root.selfName + (root.selfIp !== "" ? "  ·  " + root.selfIp : "")) : root.backend
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }

        Chip {
            icon: String.fromCodePoint(0xF0582)
            label: root.up ? "Disconnect" : "Connect"
            active: root.up
            onClicked: {
                toggler.running = false;
                toggler.running = true;
            }
        }

        Text {
            visible: root.failed
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Command failed. Run once: sudo tailscale set --operator=$USER"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.error
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, 220)
            visible: root.up && root.peers.length > 0
            clip: true
            spacing: 2
            model: root.peers

            delegate: Rectangle {
                id: row
                required property var modelData

                width: list.width
                height: 36
                radius: Theme.radiusMedium
                color: area.containsMouse ? Theme.hover : "transparent"

                Rectangle {
                    id: dot
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: row.modelData.online ? Theme.primary : Theme.outline
                }

                Text {
                    anchors.left: dot.right
                    anchors.leftMargin: Theme.spaceSm
                    anchors.right: ip.left
                    anchors.rightMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Text {
                    id: ip
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.ip
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (row.modelData.ip === "")
                            return;
                        copier.running = false;
                        copier.value = row.modelData.ip;
                        copier.running = true;
                    }
                }
            }
        }
    }
}
