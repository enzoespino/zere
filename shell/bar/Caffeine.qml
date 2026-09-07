// "Keep awake" toggle: while on, the compositor must not go idle (no screen
// lock, no screen off). Uses the Wayland idle-inhibit protocol.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 28
    implicitHeight: 28
    // Minimal hover: slightly dimmed at rest, fully opaque under the pointer.
    opacity: area.containsMouse ? 1.0 : 0.75
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    // The inhibitor needs a window; the bar's own window is used.
    // (QsWindow comes from `import Quickshell`; it is attached to this item.)
    readonly property var hostWindow: QsWindow.window

    IdleInhibitor {
        window: root.hostWindow
        enabled: ShellState.caffeine
    }

    Text {
        anchors.centerIn: parent
        // coffee (on) / coffee outline (off)
        text: ShellState.caffeine ? String.fromCodePoint(0xF0F4) : String.fromCodePoint(0xF0F4)
        font.family: Theme.fontFamily
        font.weight: Theme.barWeight
        font.pixelSize: Theme.barFontIcon
        color: Theme.barText
        style: Text.Outline
        styleColor: Theme.barTextOutline
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.caffeine = !ShellState.caffeine
    }
}
