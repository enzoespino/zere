// Default audio output volume (PipeWire).
// Wrapped by a BarItem (opens the volume dropdown). Use adjust() for the
// wheel and toggleMute() for the middle click.
import QtQuick
import Quickshell.Services.Pipewire
import "../theme"

Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink !== undefined && sink.audio !== null && sink.audio !== undefined
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property bool muted: hasAudio ? sink.audio.muted : false

    // Without binding the node, its audio properties are not valid.
    PwObjectTracker {
        objects: [root.sink]
    }

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    function toggleMute() {
        if (hasAudio)
            sink.audio.muted = !sink.audio.muted;
    }

    // delta: wheel angleDelta.y (positive = louder), 5% per notch.
    function adjust(delta) {
        if (!hasAudio)
            return;
        const step = delta > 0 ? 0.05 : -0.05;
        sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + step));
    }

    // Percentage only while the pointer is over the icon (small, slides in).
    HoverHandler {
        id: hover
    }

    Row {
        id: content
        spacing: hover.hovered ? Theme.spaceXs : 0

        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.muted ? Theme.icons.volumeMuted : Theme.icons.volume
            font.pixelSize: Theme.barFontIcon
            opacity: root.muted ? 0.6 : 1
        }

        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(root.volume * 100) + "%"
            font.pixelSize: Theme.barFontSmall - 1
            width: hover.hovered ? implicitWidth : 0
            clip: true
            opacity: hover.hovered ? (root.muted ? 0.6 : 1) : 0
            Behavior on width {
                NumberAnimation {
                    duration: Theme.animMedium
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animFast
                }
            }
        }
    }
}
