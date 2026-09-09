// Session: lock screen (ext-session-lock + PAM) and session menu.
//
// IF YOU GET LOCKED OUT (the lock screen does not respond): Ctrl+Alt+F2,
// log in and run `loginctl terminate-user $USER`.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../common"
import "../theme"
import "../services"

Scope {
    id: root

    property bool menuOpen: false
    // Unlock transition: the lock content fades out (the wallpaper stays), then the session unlocks.
    property bool unlocking: false
    // Keyboard selection in the session menu (Left/Right/Tab, Enter).
    property int menuIndex: 0
    onMenuOpenChanged: if (menuOpen) menuIndex = 0
    property string pending: ""
    property string errorText: ""
    // Other graphical login sessions on this machine: [{ id, user }].
    property var otherSessions: []

    IpcHandler {
        target: "session"

        function lock(): void {
            root.lockNow();
        }
        function menu(): void {
            root.menuOpen = !root.menuOpen;
        }
    }

    Connections {
        target: ShellState

        function onLockRequested() {
            root.lockNow();
        }
    }

    function lockNow() {
        menuOpen = false;
        errorText = "";
        sessionLock.locked = true;
        refreshSessions();
    }

    function refreshSessions() {
        sessionProbe.running = false;
        sessionProbe.running = true;
    }

    function authenticate(password) {
        if (pam.active)
            return;
        pending = password;
        errorText = "";
        pam.start();
    }

    function run(command) {
        menuOpen = false;
        Quickshell.execDetached(command);
    }

    // --- Lock ------------------------------------------------------------

    WlSessionLock {
        id: sessionLock
        locked: false

        WlSessionLockSurface {
            id: surface

            LockSurface {
                anchors.fill: parent
                screenName: surface.screen ? surface.screen.name : ""
                errorText: root.errorText
                busy: pam.active
                otherSessions: root.otherSessions
                onSubmit: password => root.authenticate(password)
                onActivateSession: id => Quickshell.execDetached(["loginctl", "activate", id])
                onPowerAction: cmd => Quickshell.execDetached(cmd)
                fadingOut: root.unlocking
            }
        }
    }

    // Fast login (`zere greeter fast on`): greetd starts this session by itself and drops a marker file;
    // the desktop loads and is locked at once, so the lock screen is the login and unlocking fades into an
    // already-running desktop (no black gap). The marker is removed so a later restart of the shell does not lock.
    Process {
        id: lockOnStart
        running: true
        command: ["sh", "-c", "f=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/zere-lock-on-start\"; [ -e \"$f\" ] && rm -f \"$f\" && echo lock"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() === "lock")
                root.lockNow()
        }
    }

    // Lists the other seat sessions (`loginctl list-sessions --no-legend`:
    // SESSION UID USER SEAT ...). Remote sessions (no seat) and the greeter
    // are ignored. Refreshed on lock and every 10 s while locked.
    Process {
        id: sessionProbe
        command: ["loginctl", "list-sessions", "--no-legend"]
        stdout: StdioCollector {
            onStreamFinished: {
                const mine = Quickshell.env("XDG_SESSION_ID") || "";
                const found = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].trim().split(/\s+/);
                    if (parts.length < 4)
                        continue;
                    const id = parts[0];
                    const user = parts[2];
                    const seat = parts[3];
                    if (id === mine || user === "greeter" || seat.indexOf("seat") !== 0)
                        continue;
                    found.push({
                        id: id,
                        user: user
                    });
                }
                root.otherSessions = found;
            }
        }
    }

    Timer {
        interval: 10000
        repeat: true
        running: sessionLock.locked
        onTriggered: root.refreshSessions()
    }

    Timer {
        id: unlockTimer
        interval: 200
        onTriggered: {
            sessionLock.locked = false;
            root.unlocking = false;
        }
    }

    PamContext {
        id: pam

        // PAM asks for the password: we provide it.
        onPamMessage: {
            if (responseRequired)
                respond(root.pending);
        }

        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success) {
                root.errorText = "";
                root.unlocking = true;
                unlockTimer.start();
            } else if (result === PamResult.MaxTries) {
                root.errorText = "Too many attempts";
            } else {
                root.errorText = "Wrong password";
            }
        }

        onError: error => {
            root.pending = "";
            root.errorText = "Authentication error";
        }
    }

    // --- Session menu (SUPER+ESC) ---------------------------------------

    OverlayPanel {
        open: root.menuOpen
        panelWidth: Theme.spaceLg * 2 + 4 * 56 + 3 * Theme.spaceMd
        panelHeight: Theme.spaceLg * 2 + 56 + 28
        onDismissed: root.menuOpen = false

        // Only the selected action's name, under the circles.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.spaceLg + 56 + 6
            text: menuRow.actions[root.menuIndex].name
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: menuRow.actions[root.menuIndex].danger === true ? Theme.error : Theme.fg
        }

        Row {
            id: menuRow
            x: Theme.spaceLg
            y: Theme.spaceLg
            spacing: Theme.spaceMd

            // Icons only, each on a round background. The selected one is
            // highlighted; Left/Right/Tab move, Enter runs it.
            component RoundButton: Rectangle {
                id: rb
                property string glyph: ""
                property bool current: false
                property int slot: 0
                property bool danger: false
                signal activated
                width: 56
                height: 56
                radius: 28
                color: danger ? (current ? Theme.errorFill : Theme.surfaceVariant) : (current ? Theme.selectFill : Theme.surfaceVariant)
                border.width: current ? 1 : 0
                border.color: danger ? Theme.error : Theme.selectBorder
                opacity: rbArea.pressed ? 0.6 : ((rbArea.containsMouse || current) ? 1.0 : 0.85)
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animFast
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.animFast
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: rb.glyph
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontIcon + 6
                    color: rb.danger ? Theme.error : (rb.current ? Theme.selectText : Theme.fg)
                }
                MouseArea {
                    id: rbArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.menuIndex = rb.slot
                    onClicked: rb.activated()
                }
            }

            readonly property var actions: [
                {
                    glyph: Theme.icons.lock,
                    name: "Lock",
                    key: "L",
                    run: () => root.lockNow()
                },
                {
                    glyph: Theme.icons.logout,
                    name: "Log out",
                    key: "O",
                    run: () => root.run(["uwsm", "stop"])
                },
                {
                    glyph: Theme.icons.restart,
                    name: "Restart",
                    key: "R",
                    run: () => root.run(["systemctl", "reboot"])
                },
                {
                    glyph: Theme.icons.power,
                    name: "Shut down",
                    key: "P",
                    danger: true,
                    run: () => root.run(["systemctl", "poweroff"])
                }
            ]

            Repeater {
                model: menuRow.actions

                delegate: RoundButton {
                    required property var modelData
                    required property int index
                    glyph: modelData.glyph
                    danger: modelData.danger === true
                    current: root.menuIndex === index
                    slot: index
                    onActivated: modelData.run()
                }
            }

            Repeater {
                model: menuRow.actions
                delegate: Shortcut {
                    required property var modelData
                    sequence: modelData.key
                    enabled: root.menuOpen
                    onActivated: modelData.run()
                }
            }

            Shortcut {
                sequence: "Right"
                enabled: root.menuOpen
                onActivated: root.menuIndex = (root.menuIndex + 1) % 4
            }
            Shortcut {
                sequence: "Tab"
                enabled: root.menuOpen
                onActivated: root.menuIndex = (root.menuIndex + 1) % 4
            }
            Shortcut {
                sequence: "Left"
                enabled: root.menuOpen
                onActivated: root.menuIndex = (root.menuIndex + 3) % 4
            }
            Shortcut {
                sequence: "Backtab"
                enabled: root.menuOpen
                onActivated: root.menuIndex = (root.menuIndex + 3) % 4
            }
            Shortcut {
                sequence: "Return"
                enabled: root.menuOpen
                onActivated: menuRow.actions[root.menuIndex].run()
            }
            Shortcut {
                sequence: "Enter"
                enabled: root.menuOpen
                onActivated: menuRow.actions[root.menuIndex].run()
            }
        }
    }
}
