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
    // Other login users on this machine: [{ user, id }]; id is the user's open session ("" = not logged in).
    property var otherUsers: []
    property var seatSessions: []
    property var loginUsers: []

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

    // Login timeline (~/.local/state/zere/login-timeline.log, last 200 lines): where the seconds go around login.
    function trace(msg) {
        Quickshell.execDetached(["sh", "-c", "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/zere\"; mkdir -p \"$d\"; f=\"$d/login-timeline.log\"; printf \"%s %s\\n\" \"$(date +%T.%3N)\" \"$1\" >> \"$f\"; tail -n 200 \"$f\" > \"$f.tmp\" && mv \"$f.tmp\" \"$f\"", "sh", msg]);
    }

    function lockNow() {
        menuOpen = false;
        errorText = "";
        trace("lock requested");
        sessionLock.locked = true;
        // Tells the fast-login watchdog (zere-session) that the desktop is locked.
        Quickshell.execDetached(["sh", "-c", ": > \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/zere-locked\""]);
        refreshSessions();
    }

    function refreshSessions() {
        sessionProbe.running = false;
        sessionProbe.running = true;
        userProbe.running = false;
        userProbe.running = true;
    }

    // Users of this machine (the same list as the login screen) joined with their open sessions. With no user
    // list (getent failed) the users that have a session are shown, as before.
    function rebuildUsers() {
        const byUser = {};
        for (const x of seatSessions)
            byUser[x.user] = x.id;
        const names = loginUsers.length > 0 ? loginUsers : seatSessions.map(x => x.user);
        const me = Quickshell.env("USER") || "";
        otherUsers = names.filter(n => n !== me).map(n => ({
                    user: n,
                    id: byUser[n] || ""
                }));
    }

    // Switch to another user: jump to the session they already have, or open the login screen on its own
    // console (zere-greeter-switch.service, installed by `zere greeter on`) so they can log in.
    function switchTo(user, id) {
        if (id !== "") {
            Quickshell.execDetached(["loginctl", "activate", id]);
            return;
        }
        switchProc.running = false;
        switchProc.running = true;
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
                otherUsers: root.otherUsers
                onSubmit: password => root.authenticate(password)
                onSwitchUser: (user, id) => root.switchTo(user, id)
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
                root.seatSessions = found;
                root.rebuildUsers();
            }
        }
    }

    // Login users (uid >= 1000 with a real shell), like the login screen lists them.
    Process {
        id: userProbe
        command: ["sh", "-c", "getent passwd | awk -F: '$3>=1000 && $3<60000 && $7 !~ /(nologin|false)$/ {print $1}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loginUsers = text.split("\n").map(l => l.trim()).filter(l => l !== "");
                root.rebuildUsers();
            }
        }
    }

    // Open the login screen on a console of its own and move to it. Prints missing / failed / ok.
    Process {
        id: switchProc
        command: ["sh", "-c", "if ! systemctl cat zere-greeter-switch.service >/dev/null 2>&1; then echo missing; exit 0; fi; " + "greeter_id() { loginctl list-sessions --no-legend | while read -r id uid user seat rest; do [ \"$user\" = greeter ] && { echo \"$id\"; break; }; done; }; " + "g=$(greeter_id); if [ -z \"$g\" ]; then systemctl start zere-greeter-switch.service || { echo failed; exit 0; }; for i in 1 2 3 4 5 6; do sleep 0.5; g=$(greeter_id); [ -n \"$g\" ] && break; done; fi; " + "[ -n \"$g\" ] && loginctl activate \"$g\" && echo ok || echo failed"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.trim();
                if (r === "missing")
                    root.errorText = "Run: zere greeter on";
                else if (r !== "ok")
                    root.errorText = "Could not open the login screen";
            }
        }
    }

    Timer {
        interval: 10000
        repeat: true
        running: sessionLock.locked
        onTriggered: root.refreshSessions()
    }

    // After the password the lock content fades out (200 ms), then the session unlocks as soon as the desktop
    // wallpaper has been drawn on every screen (at most 4 s), so the lock screen stays up instead of a black gap.
    property int drawWaited: 0
    Timer {
        id: unlockTimer
        interval: 200
        onTriggered: {
            root.drawWaited = 0;
            drawWait.start();
        }
    }
    Timer {
        id: drawWait
        interval: 100
        repeat: true
        onTriggered: {
            root.drawWaited += 100;
            if (ShellState.desktopDrawn || root.drawWaited >= 4000) {
                stop();
                root.trace("unlock (desktop drawn=" + ShellState.desktopDrawn + ", waited " + root.drawWaited + " ms)");
                sessionLock.locked = false;
                root.unlocking = false;
            }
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
                root.trace("password accepted");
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
