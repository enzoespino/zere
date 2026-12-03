// Greeter content: blurred wallpaper, big clock, transparent password field
// with animated masking dots, small power buttons. Talks to greetd through
// Quickshell.Services.Greetd.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

Item {
    id: root

    readonly property string cacheDir: "/var/cache/zere-greeter"
    // greetd runs this through the user's login shell as ONE joined string (quotes are lost),
    // so it must be a single executable: /usr/local/bin/zere-session (installed by greeter.sh)
    // sets up the user, starts uwsm and discards its output (no console flash).
    readonly property var sessionCommand: ["/usr/local/bin/zere-session"]

    // Login accepted: clock, field, buttons and the blur melt away (0.22 s) leaving the plain wallpaper,
    // then the session starts. Hyprland paints the same wallpaper, so the hand-over looks continuous.
    property bool leaving: false
    property real uiOpacity: leaving ? 0 : 1
    Behavior on uiOpacity {
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutQuad
        }
    }
    Timer {
        id: launchTimer
        interval: 230
        onTriggered: Greetd.launch(root.sessionCommand)
    }

    property string userName: ""
    // Login users found on this machine (getent passwd, uid >= 1000).
    property var users: []
    property bool usersReady: false
    property bool lastReady: false
    property string lastName: ""
    // "user" (typing a name; only when no user list is available) | "password"
    // (greetd asked for a response) | "wait" (talking to greetd / launching)
    property string phase: "wait"
    property string prompt: "Password"
    property string errorText: ""
    property bool echoInput: false

    // --- greetd -----------------------------------------------------------

    function startSession(name) {
        const n = name.trim();
        if (n === "")
            return;
        errorText = "";
        userName = n;
        phase = "wait";
        Greetd.createSession(n);
    }

    // Cancel what greetd has open and start a new attempt for the same user. The pause lets greetd finish the
    // cancel: asking for a new session while the old one is still closing is what returned an error.
    property int retries: 0
    function restart() {
        phase = "wait";
        Greetd.cancelSession();
        retryTimer.restart();
    }

    Timer {
        id: retryTimer
        interval: 250
        onTriggered: Greetd.createSession(root.userName)
    }

    function submitPassword() {
        phase = "wait";
        Greetd.respond(input.text);
        input.text = "";
    }

    function resetToUser() {
        Greetd.cancelSession();
        input.text = "";
        phase = "user";
        errorText = "";
        input.forceActiveFocus();
    }

    // Start with the last user (or the only / first one): straight to the password.
    function pickInitialUser() {
        if (!usersReady || !lastReady || userName !== "" || phase !== "wait")
            return;
        if (users.length === 0) {
            phase = "user";
            input.forceActiveFocus();
            return;
        }
        startSession(users.indexOf(lastName) >= 0 ? lastName : users[0]);
    }

    // Tab / Shift+Tab: next / previous user.
    function cycleUser(step) {
        if (users.length < 2)
            return;
        const i = users.indexOf(userName);
        const n = users[(i + step + users.length) % users.length];
        switchUser(n);
    }

    function switchUser(name) {
        if (name === userName || phase === "wait")
            return;
        Greetd.cancelSession();
        input.text = "";
        errorText = "";
        startSession(name);
    }

    Process {
        id: userList
        command: ["sh", "-c", "getent passwd | awk -F: '$3>=1000 && $3<60000 && $7 !~ /(nologin|false)$/ {print $1}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.users = text.split("\n").map(l => l.trim()).filter(l => l !== "");
                root.usersReady = true;
                root.pickInitialUser();
            }
        }
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error) {
                root.errorText = message;
                return;
            }
            if (responseRequired) {
                root.retries = 0;
                root.prompt = message.replace(/:\s*$/, "");
                root.echoInput = echoResponse;
                root.phase = "password";
                input.text = "";
                input.forceActiveFocus();
            }
        }

        function onAuthFailure(message) {
            root.errorText = message !== "" ? message : "Authentication failed";
            input.text = "";
            // Start over with the same user so a retry asks for the password again.
            root.restart();
        }

        function onReadyToLaunch() {
            lastUser.setText(root.userName);
            root.leaving = true;
            launchTimer.start();
        }

        function onError(error) {
            root.leaving = false;
            launchTimer.stop();
            root.errorText = error;
            // A greetd error is usually a hiccup (a session still closing): ask for the password again
            // for the same user instead of dropping back to the "type your user name" prompt. That prompt
            // only appears when there is no user list or the error repeats.
            if (root.users.length > 0 && root.userName !== "" && root.retries < 2) {
                root.retries++;
                root.restart();
            } else {
                root.phase = "user";
            }
        }
    }

    // --- remember the last user ---------------------------------------------

    FileView {
        id: lastUser
        path: root.cacheDir + "/last-user"
        printErrors: false
        onLoaded: {
            root.lastName = text().trim();
            root.lastReady = true;
            root.pickInitialUser();
        }
        onLoadFailed: {
            root.lastReady = true;
            root.pickInitialUser();
        }
    }

    // --- background ---------------------------------------------------------

    // The selected user's own wallpaper (copied by that user's shell to
    // /var/lib/zere-greeter/wallpapers/<user>.jpg), blurred; falls back to the
    // default picture. Two layers cross-fade when the user changes.
    readonly property string defaultWallpaper: "file:///usr/share/zere-greeter/wallpaper.jpg"
    readonly property string wantedWallpaper: /^[a-z_][a-z0-9_-]*$/.test(userName) ? "file:///var/lib/zere-greeter/wallpapers/" + userName + ".jpg" : defaultWallpaper
    property bool useB: false

    onWantedWallpaperChanged: {
        const next = useB ? bgA : bgB;
        if (next.source.toString() === wantedWallpaper && next.status === Image.Ready)
            useB = !useB;   // already loaded (switching back to a previous user)
        else
            next.source = wantedWallpaper;
    }

    Item {
        id: bgStack
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Image {
            id: bgA
            anchors.fill: parent
            source: root.defaultWallpaper
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: root.useB ? 0 : 1
            // no crossfade: the picture switches without a visible animation
            onStatusChanged: {
                if (status === Image.Error && source !== root.defaultWallpaper)
                    source = root.defaultWallpaper;
                else if (status === Image.Ready && root.useB)
                    root.useB = false;
            }
        }

        Image {
            id: bgB
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: root.useB ? 1 : 0
            // no crossfade: the picture switches without a visible animation
            onStatusChanged: {
                if (status === Image.Error && source !== root.defaultWallpaper)
                    source = root.defaultWallpaper;
                else if (status === Image.Ready && !root.useB)
                    root.useB = true;
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: bgStack
        blurEnabled: true
        blur: root.uiOpacity
        blurMax: 64
        visible: bgA.status === Image.Ready || bgB.status === Image.Ready
    }

    Rectangle {
        anchors.fill: parent
        color: GreeterTheme.scrim
        opacity: root.uiOpacity
    }

    // --- clock --------------------------------------------------------------

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Column {
        opacity: root.uiOpacity
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -root.height * 0.08
        spacing: 24

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.family: GreeterTheme.fontFamily
            font.pixelSize: 112
            font.bold: true
            color: GreeterTheme.text
        }

        // User name (click to change user) or the user entry itself.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 360
            height: 56

            // No visible frame (same as the lock screen): only the typed text,
            // the placeholder or the animated dots are drawn.

            // Hidden input that captures the keystrokes; the visible part is
            // either the typed text (user name / echoed) or animated dots.
            TextInput {
                id: input
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: TextInput.AlignHCenter
                font.family: GreeterTheme.fontFamily
                font.pixelSize: 18
                color: GreeterTheme.text
                echoMode: (root.phase === "password" && !root.echoInput) ? TextInput.Password : TextInput.Normal
                // Dots are drawn separately for the password phase.
                opacity: (root.phase === "password" && !root.echoInput) ? 0 : 1
                enabled: root.phase !== "wait"
                focus: true
                cursorVisible: false

                onAccepted: {
                    if (root.phase === "user")
                        root.startSession(text);
                    else if (root.phase === "password")
                        root.submitPassword();
                }

                Keys.onTabPressed: root.cycleUser(1)
                Keys.onBacktabPressed: root.cycleUser(-1)
                Keys.onEscapePressed: { if (root.users.length === 0) root.resetToUser(); }
            }

            Text {
                anchors.centerIn: parent
                // Only the user-name entry has a hint; the password field shows just dots.
                visible: input.text.length === 0 && root.phase === "user"
                text: "Username"
                font.family: GreeterTheme.fontFamily
                font.pixelSize: 18
                color: GreeterTheme.textDim
            }

            Text {
                anchors.centerIn: parent
                visible: root.phase === "wait"
                text: "…"
                font.family: GreeterTheme.fontFamily
                font.pixelSize: 24
                color: GreeterTheme.textDim
            }

            // Animated masking dots.
            Row {
                anchors.centerIn: parent
                spacing: 10
                visible: root.phase === "password" && !root.echoInput

                Repeater {
                    model: input.text.length

                    Rectangle {
                        id: dot
                        property bool shown: false
                        width: 12
                        height: 12
                        radius: 6
                        color: GreeterTheme.text
                        scale: shown ? 1 : 0
                        opacity: shown ? 1 : 0
                        Component.onCompleted: shown = true

                        Behavior on scale {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutBack
                            }
                        }
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 150
                            }
                        }
                    }
                }
            }
        }

        // Greeting / error line
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 24
            text: root.errorText !== "" ? root.errorText : Qt.formatDateTime(clock.date, "dddd, d MMMM")
            font.family: GreeterTheme.fontFamily
            font.pixelSize: 16
            color: root.errorText !== "" ? GreeterTheme.error : GreeterTheme.textDim

            MouseArea {
                anchors.fill: parent
                enabled: root.phase === "password" && root.errorText === "" && root.users.length === 0
                cursorShape: Qt.PointingHandCursor
                onClicked: root.resetToUser()
            }
        }
    }

    // --- power buttons (bottom-right) --------------------------------------

    Process {
        id: power
    }

    function run(cmd) {
        power.command = ["systemctl", cmd];
        power.running = true;
    }

    Row {
        opacity: root.uiOpacity
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        spacing: 22

        Repeater {
            model: [
                {
                    icon: String.fromCodePoint(0xF0709),
                    cmd: "reboot"
                },
                {
                    icon: String.fromCodePoint(0xF0425),
                    cmd: "poweroff"
                }
            ]

            Text {
                required property var modelData
                text: modelData.icon
                font.family: GreeterTheme.fontFamily
                font.pixelSize: 22
                color: GreeterTheme.text
                opacity: hover.containsMouse ? 0.95 : 0.45
                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.run(parent.modelData.cmd)
                }
            }
        }
    }

    // --- users (bottom-left) ----------------------------------------------------
    // The active user is a round profile picture (~/.face, copied by that user's
    // shell; a letter when there is none). Hovering it shows the name and the
    // other users' pictures.

    component Avatar: Item {
        id: av
        property string name: ""
        property int size: 48
        property bool current: false
        width: size
        height: size

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: GreeterTheme.text
            opacity: 0.16
            border.width: av.current ? 2 : 0
            border.color: GreeterTheme.text
        }
        Text {
            anchors.centerIn: parent
            visible: pic.status !== Image.Ready
            text: av.name.length > 0 ? av.name.charAt(0).toUpperCase() : "?"
            font.family: GreeterTheme.fontFamily
            font.pixelSize: av.size * 0.42
            font.bold: true
            color: GreeterTheme.text
        }
        Image {
            id: pic
            anchors.fill: parent
            source: /^[a-z_][a-z0-9_-]*$/.test(av.name) ? "file:///var/lib/zere-greeter/avatars/" + av.name + ".png" : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
            sourceSize.width: av.size * 2
            sourceSize.height: av.size * 2
        }
        MultiEffect {
            anchors.fill: parent
            source: pic
            visible: pic.status === Image.Ready
            maskEnabled: true
            maskSource: maskShape
        }
        Item {
            id: maskShape
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                anchors.fill: parent
                radius: width / 2
            }
        }
    }

    Item {
        id: userMenu
        opacity: root.uiOpacity
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28
        width: 260
        // Tall enough to hover the whole stack (others above, active at the bottom).
        height: userColumn.implicitHeight
        visible: root.userName !== ""

        HoverHandler {
            id: menuHover
        }

        Column {
            id: userColumn
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            spacing: 12

            // Other accounts: stacked vertically above the active one, only on hover.
            Repeater {
                model: root.users.filter(u => u !== root.userName)

                Row {
                    id: other
                    required property string modelData
                    visible: menuHover.hovered
                    spacing: 12
                    opacity: otherHover.containsMouse ? 1.0 : 0.7

                    Item {
                        width: 48
                        height: 40
                        Avatar {
                            anchors.centerIn: parent
                            name: other.modelData
                            size: 40
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: other.modelData
                        font.family: GreeterTheme.fontFamily
                        font.pixelSize: 14
                        color: GreeterTheme.text
                    }

                    MouseArea {
                        id: otherHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.switchUser(other.modelData)
                    }
                }
            }

            // Active account: round picture; its name appears on hover.
            Row {
                spacing: 12

                Avatar {
                    name: root.userName
                    size: 48
                    current: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: menuHover.hovered
                    text: root.userName
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                    color: GreeterTheme.text
                }
            }
        }
    }

    Component.onCompleted: input.forceActiveFocus()
}
