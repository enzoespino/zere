// Dropdown host: the single panel that unfolds under the bar for the
// calendar, control panel, volume, network, tailscale, media, updates and activity.
// ShellState.dropdown says which one is open and ShellState.dropdownX where
// it hangs from (screen pixels). Click outside or Escape closes it.
// The input mask leaves the bar area free, so a click on another bar item
// switches dropdowns directly.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../common"
import "../theme"
import "../services"

PanelWindow {
    id: root

    readonly property bool shown: ShellState.dropdown !== ""
    readonly property int pad: Theme.spaceMd
    readonly property int topEdge: Theme.barMarginTop + Theme.barHeight

    // Appear progress (0 to 1), restarted every time the dropdown opens.
    property real t: 1
    // Cross-fade of the content when switching dropdowns while already open.
    property real swap: 1
    // True once the open animation has finished. Position and size only
    // animate while settled, so a freshly opened panel never flies in from
    // the left (the window width is still 0 on the very first frame).
    property bool settled: false

    function sourceFor(name) {
        switch (name) {
        case "calendar":
            return "CalendarDropdown.qml";
        case "control":
            return "../control/ControlContent.qml";
        case "volume":
            return "VolumeDropdown.qml";
        case "network":
            return "NetworkDropdown.qml";
        case "tailscale":
            return "TailscaleDropdown.qml";
        case "bitwarden":
            return "BitwardenDropdown.qml";
        case "media":
            return "MediaDropdown.qml";
        case "updates":
            return "UpdatesDropdown.qml";
        case "activity":
            return "ActivityDropdown.qml";
        default:
            return "";
        }
    }

    screen: ShellState.focusedScreen
    visible: shown

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        item: catcher
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "zere-overlay"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onShownChanged: {
        if (shown) {
            t = 0;
            swap = 1;
            appear.restart();
        } else {
            appear.stop();
            settled = false;
        }
    }

    Connections {
        target: ShellState

        // Switching to another dropdown while open: cross-fade the content.
        function onDropdownChanged() {
            if (ShellState.dropdown !== "" && root.settled) {
                root.swap = 0;
                swapFade.restart();
            }
        }
    }

    NumberAnimation {
        id: appear
        target: root
        property: "t"
        from: 0
        to: 1
        duration: Theme.animMedium
        easing.type: Easing.OutCubic
        onFinished: root.settled = true
    }

    NumberAnimation {
        id: swapFade
        target: root
        property: "swap"
        from: 0
        to: 1
        duration: Theme.animMedium
        easing.type: Easing.OutCubic
    }

    // `quickshell -c zere ipc call control toggle|show|hide`
    IpcHandler {
        target: "control"

        function toggle(): void {
            ShellState.toggleDropdown("control", root.defaultX());
        }
        function show(): void {
            ShellState.openDropdown("control", root.defaultX());
        }
        function hide(): void {
            if (ShellState.dropdown === "control")
                ShellState.closeDropdown();
        }
    }

    // Where IPC-opened dropdowns hang from: near the right end of the bar.
    function defaultX() {
        const s = ShellState.focusedScreen;
        return s ? s.width - 120 : 800;
    }

    Shortcut {
        sequence: "Escape"
        onActivated: ShellState.closeDropdown()
    }

    // Everything below the bar closes the dropdown when clicked.
    Item {
        id: catcher
        x: 0
        y: root.topEdge
        width: root.width
        height: root.height - root.topEdge

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeDropdown()
        }
    }

    GlassSurface {
        id: card

        readonly property real margin: Theme.barMarginSide

        width: (loader.item ? loader.item.implicitWidth : 0) + root.pad * 2
        height: (loader.item ? loader.item.implicitHeight : 0) + root.pad * 2
        x: Math.max(margin, Math.min(root.width - width - margin, ShellState.dropdownX - width / 2))
        y: root.topEdge + 8 - (1 - root.t) * 8
        // Hidden until the window has a size and the content is loaded.
        opacity: (root.width > 0 && loader.item) ? root.t : 0
        scale: 0.96 + 0.04 * root.t
        transformOrigin: Item.Top
        clip: true

        // Width, height and x animate only when switching between open dropdowns.
        Behavior on width {
            enabled: root.settled
            NumberAnimation {
                duration: Theme.animMedium
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            enabled: root.settled
            NumberAnimation {
                duration: Theme.animMedium
                easing.type: Easing.OutCubic
            }
        }
        Behavior on x {
            enabled: root.settled
            NumberAnimation {
                duration: Theme.animMedium
                easing.type: Easing.OutCubic
            }
        }

        // Clicks inside the card must not close it.
        MouseArea {
            anchors.fill: parent
        }

        Loader {
            id: loader
            x: root.pad
            y: root.pad
            active: root.shown
            opacity: root.swap
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            source: root.sourceFor(ShellState.dropdown)
        }
    }
}
