// OSD: appears bottom center for 1.4 s after a volume or mute change (media
// keys, bar wheel, control panel) or a brightness change. Brightness is
// pushed by the keybinds: `quickshell -c zere ipc call osd brightness`.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import "../theme"
import "../services"

Scope {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink !== undefined && sink.audio !== null && sink.audio !== undefined
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property bool muted: hasAudio ? sink.audio.muted : false

    // What the OSD shows now: "volume" or "brightness".
    property string kind: "volume"
    property real brightnessLevel: 0

    readonly property bool isBrightness: kind === "brightness"
    readonly property real level: isBrightness ? brightnessLevel : volume
    readonly property bool dimmed: isBrightness ? false : muted

    // Ignore startup changes (PipeWire emits initial values).
    property bool armed: false
    property bool shown: false

    // Appear progress with a springy overshoot; the window stays mapped
    // until the hide animation has settled.
    property real appear: shown ? 1 : 0

    Behavior on appear {
        SpringAnimation {
            spring: 3.2
            damping: 0.3
            epsilon: 0.005
        }
    }

    PwObjectTracker {
        objects: [root.sink]
    }

    Timer {
        interval: 2500
        running: true
        onTriggered: root.armed = true
    }

    Timer {
        id: hideTimer
        interval: 1400
        onTriggered: root.shown = false
    }

    Connections {
        target: root.hasAudio ? root.sink.audio : null

        function onVolumeChanged() {
            root.pulse();
        }
        function onMutedChanged() {
            root.pulse();
        }
    }

    function pulse() {
        if (!armed)
            return;
        kind = "volume";
        shown = true;
        hideTimer.restart();
    }

    // Reads the backlight (`brightnessctl -m`: name,class,value,percent,max).
    Process {
        id: brightnessProbe
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(",");
                if (parts.length < 4)
                    return;
                const pct = parseInt(parts[3]);
                if (isNaN(pct))
                    return;
                root.brightnessLevel = Math.max(0, Math.min(1, pct / 100));
                root.kind = "brightness";
                root.shown = true;
                hideTimer.restart();
            }
        }
    }

    // `quickshell -c zere ipc call osd brightness`
    IpcHandler {
        target: "osd"

        function brightness(): void {
            brightnessProbe.running = false;
            brightnessProbe.running = true;
        }
    }

    PanelWindow {
        screen: ShellState.focusedScreen
        visible: root.shown || root.appear > 0.01

        anchors {
            bottom: true
        }
        margins {
            bottom: 56
        }
        implicitWidth: 260
        implicitHeight: 32
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "zere-osd"

        // Just the bar: no panel, no icon, no numbers.
        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 8 + (1 - root.appear) * 12
            width: 200
            height: 6
            radius: 3
            color: Qt.rgba(0, 0, 0, 0.45)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)
            opacity: Math.max(0, Math.min(1, root.appear))

            Rectangle {
                width: parent.width * (root.dimmed ? 0 : Math.max(0, Math.min(1, root.level)))
                height: parent.height
                radius: 3
                color: "#ffffff"

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.animFast
                    }
                }
            }
        }
    }
}
