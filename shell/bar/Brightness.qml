// Screen brightness (laptops / backlight devices). Wheel: +-5%.
// Invisible when /sys/class/backlight has no device (desktops, VMs).
import QtQuick
import Quickshell.Io
import "../theme"

Item {
    id: root

    property bool hasBacklight: false
    property int percent: 0

    visible: hasBacklight
    implicitWidth: hasBacklight ? content.implicitWidth + Theme.spaceSm * 2 : 0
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
        command: ["sh", "-c", "ls /sys/class/backlight 2>/dev/null | head -n 1"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.hasBacklight = text.trim() !== "";
                if (root.hasBacklight)
                    root.refresh();
            }
        }
    }

    // `brightnessctl -m` prints: device,class,current,percent%,max
    Process {
        id: reader
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                if (f.length >= 4) {
                    const v = parseInt(f[3]);
                    if (!isNaN(v))
                        root.percent = v;
                }
            }
        }
    }

    Process {
        id: setter
        property string arg: "5%+"
        command: ["brightnessctl", "set", arg]
        onExited: root.refresh()
    }

    function refresh() {
        if (!reader.running)
            reader.running = true;
    }

    Timer {
        interval: 5000
        running: root.hasBacklight
        repeat: true
        onTriggered: root.refresh()
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Theme.spaceXs

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: String.fromCodePoint(0xF00DF)
            font.family: Theme.fontFamily
            font.weight: Theme.barWeight
            font.pixelSize: Theme.barFontIcon
            color: Theme.barText
            style: Text.Outline
            styleColor: Theme.barTextOutline
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.percent + "%"
            font.family: Theme.fontFamily
            font.weight: Theme.barWeight
            font.pixelSize: Theme.barFontNormal
            color: Theme.barText
            style: Text.Outline
            styleColor: Theme.barTextOutline
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true

        onWheel: wheel => {
            setter.running = false;
            setter.arg = wheel.angleDelta.y > 0 ? "5%+" : "5%-";
            setter.running = true;
        }
    }
}
