// Overlay panel (launcher, control center, menus...).
// A transparent fullscreen window on the focused monitor:
// click outside or Escape closes it. Content goes inside the box.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: root

    property bool open: false
    property real panelWidth: 600
    property real panelHeight: 400
    // "center" | "right"
    property string placement: "center"
    signal dismissed

    default property alias content: holder.data

    screen: ShellState.focusedScreen
    visible: open

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "zere-overlay"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Shortcut {
        sequence: "Escape"
        onActivated: root.dismissed()
    }

    // Click outside the box: close.
    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissed()
    }

    GlassSurface {
        id: card
        width: root.panelWidth
        height: root.panelHeight
        x: root.placement === "right" ? parent.width - width - Theme.barMarginSide : (parent.width - width) / 2
        y: root.placement === "right" ? Theme.barMarginTop * 2 + Theme.barHeight : parent.height / 5
        radius: Theme.radiusLarge
        clip: true

        // Clicks inside the box must not close the panel.
        MouseArea {
            anchors.fill: parent
        }

        Item {
            id: holder
            anchors.fill: parent
        }
    }
}
