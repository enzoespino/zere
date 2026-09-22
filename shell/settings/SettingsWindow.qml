// Settings launcher (SUPER+COMMA, control panel).
// The window itself (SettingsWindowImpl) is created from scratch every time it
// is opened and destroyed when it closes, however it was closed (Esc, close
// button, SUPER+Q): no stale `visible` state to get stuck on.
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

Scope {
    id: root

    property bool shown: false
    property double lastOpen: 0

    function open() {
        // The shortcut is bound twice (key name and keycode): ignore a repeat.
        const now = Date.now();
        if (now - lastOpen < 400)
            return;
        lastOpen = now;
        if (shown) {
            // Already open (or stale): destroy it and create a fresh one.
            shown = false;
            reopen.restart();
        } else {
            shown = true;
        }
    }

    Timer {
        id: reopen
        interval: 120
        onTriggered: root.shown = true
    }

    Connections {
        target: ShellState
        function onSettingsRequested() {
            root.open();
        }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            root.open();
        }
        function show(): void {
            root.open();
        }
        function open(): void {
            root.open();
        }
        function hide(): void {
            root.shown = false;
        }
    }

    LazyLoader {
        active: root.shown

        SettingsWindowImpl {
            onVisibleChanged: if (!visible) root.shown = false
        }
    }
}
