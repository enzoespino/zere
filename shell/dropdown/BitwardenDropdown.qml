// Bitwarden quick access: type the master password here (nothing is shown), search your vault and copy a
// password, user name or 2FA code without opening the app. Uses the official CLI (`bw`, package
// bitwarden-cli). The session key lives only in memory (ShellState.bwSession) and is dropped after 5 minutes
// without use or with the lock button. Passwords go to the clipboard through `wl-copy --paste-once` and are
// cleared after 30 seconds. Loaded by the dropdown host under the bar.
import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 340
    implicitHeight: col.implicitHeight + Theme.spaceMd * 2

    // "checking" | "missing" (no bw) | "login" (never logged in) | "locked" | "unlocked"
    property string mode: "checking"
    property string message: ""
    property bool busy: false
    property var items: []
    property string query: ""

    readonly property bool unlocked: ShellState.bwSession !== ""

    function refresh() {
        if (!statusProc.running)
            statusProc.running = true;
    }

    function unlock(pw) {
        if (unlockProc.running || pw === "")
            return;
        message = "";
        busy = true;
        unlockProc.password = pw;
        unlockProc.running = true;
    }

    function search() {
        if (!listProc.running) {
            ShellState.bwTouch();
            listProc.running = true;
        }
    }

    function copy(id, what) {
        ShellState.bwTouch();
        copyProc.command = ["sh", "-c", 'v="$(bw get "$2" "$1" --nointeraction)" || exit 1; printf %s "$v" | wl-copy' + (what === "password" ? " --paste-once" : "") + '; (sleep 30; wl-copy --clear) >/dev/null 2>&1 &', "sh", id, what];
        copyProc.running = false;
        copyProc.running = true;
        ShellState.closeDropdown();
    }

    function lock() {
        ShellState.bwSession = "";
        items = [];
        Quickshell.execDetached(["bw", "lock"]);
        mode = "locked";
    }

    Component.onCompleted: refresh()

    // `bw status` works without a session: unauthenticated | locked | unlocked
    Process {
        id: statusProc
        command: ["sh", "-c", "command -v bw >/dev/null 2>&1 && bw status || echo missing"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const st = JSON.parse(text).status;
                    if (st === "unauthenticated")
                        root.mode = "login";
                    else if (ShellState.bwSession !== "")
                        root.mode = "unlocked";
                    else
                        root.mode = "locked";
                } catch (e) {
                    root.mode = "missing";
                }
                if (root.mode === "unlocked")
                    root.search();
                else if (root.mode === "locked")
                    pwField.input.forceActiveFocus();
                else if (root.mode === "login")
                    emailField.input.forceActiveFocus();
            }
        }
    }

    // Log in to the account from here (first time only). Email, master password and, if the account has
    // two-step login with an authenticator app, the 6 digit code. They reach `bw` only through the
    // environment of this one process. A self-hosted server (Settings > Bar) is configured first.
    Process {
        id: loginProc
        property string password: ""
        property string email: ""
        property string code: ""
        property string clientId: ""
        property string clientSecret: ""
        // API key: `bw login --apikey` needs no 2FA and no new-device e-mail code; it logs in but does not
        // unlock, so the master password is used right after, in the same process.
        command: ["sh", "-c", [
            'if [ -n "$ZERE_BW_SERVER" ]; then bw config server "$ZERE_BW_SERVER" >/dev/null 2>&1; fi',
            'if [ -n "$BW_CLIENTID" ]; then',
            '  bw login --apikey --nointeraction >/dev/null || exit 1',
            '  exec bw unlock --passwordenv ZERE_BW_PW --raw --nointeraction',
            'fi',
            'if [ -n "$ZERE_BW_CODE" ]; then',
            '  exec bw login "$ZERE_BW_EMAIL" --passwordenv ZERE_BW_PW --method 0 --code "$ZERE_BW_CODE" --raw --nointeraction',
            'fi',
            'exec bw login "$ZERE_BW_EMAIL" --passwordenv ZERE_BW_PW --raw --nointeraction'
        ].join("\n")]
        environment: ({
                ZERE_BW_EMAIL: loginProc.email,
                ZERE_BW_PW: loginProc.password,
                ZERE_BW_CODE: loginProc.code,
                BW_CLIENTID: loginProc.clientId,
                BW_CLIENTSECRET: loginProc.clientSecret,
                ZERE_BW_SERVER: ShellState.bitwardenMode === "selfhosted" ? ShellState.bitwardenUrl : ""
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const key = text.trim();
                if (key !== "") {
                    ShellState.bwSession = key;
                    ShellState.bwTouch();
                    root.mode = "unlocked";
                    root.search();
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const e = text.trim().split("\n").slice(0, 3).join(" ");
                if (e !== "" && ShellState.bwSession === "")
                    root.message = e.length > 200 ? e.slice(0, 200) + "…" : e;
            }
        }
        onExited: (code, st) => {
            loginProc.password = "";
            loginProc.code = "";
            loginProc.clientSecret = "";
            root.busy = false;
        }
    }

    // true: log in with the account's API key (Settings > Security > View API key in the web vault) instead of
    // e-mail + 2FA. Done once; afterwards only the master password is needed, as with the 2FA path.
    property bool useApiKey: false

    function login() {
        if (loginProc.running)
            return;
        message = "";
        if (useApiKey) {
            if (idField.input.text === "" || secretField.input.text === "" || loginPwField.input.text === "")
                return;
            loginProc.clientId = idField.input.text.trim();
            loginProc.clientSecret = secretField.input.text.trim();
            loginProc.email = "";
            loginProc.code = "";
            secretField.input.text = "";
        } else {
            if (emailField.input.text === "" || loginPwField.input.text === "")
                return;
            ShellState.bwEmail = emailField.input.text;
            loginProc.clientId = "";
            loginProc.clientSecret = "";
            loginProc.email = emailField.input.text.trim();
            loginProc.code = codeField.input.text.replace(/\s/g, "");
            codeField.input.text = "";
        }
        busy = true;
        loginProc.password = loginPwField.input.text;
        loginPwField.input.text = "";
        loginProc.running = true;
    }

    // Text box used by the unlock and login forms. `secret` hides what is typed.
    component Field: Rectangle {
        id: f
        property alias input: ti
        property string placeholder: ""
        property bool secret: false
        signal accepted
        width: parent ? parent.width : 0
        height: 44
        radius: Theme.radiusMedium
        color: Theme.surfaceVariant
        opacity: root.busy ? 0.6 : 1

        TextInput {
            id: ti
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceMd
            anchors.rightMargin: Theme.spaceMd
            verticalAlignment: TextInput.AlignVCenter
            echoMode: f.secret ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            enabled: !root.busy
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fg
            clip: true
            onAccepted: f.accepted()

            Text {
                visible: ti.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: f.placeholder
                font: ti.font
                color: Theme.fgVariant
            }
        }
    }

    // The master password travels in the environment of this one process only.
    Process {
        id: unlockProc
        property string password: ""
        command: ["bw", "unlock", "--passwordenv", "ZERE_BW_PW", "--raw", "--nointeraction"]
        environment: ({
                ZERE_BW_PW: unlockProc.password
            })
        stdout: StdioCollector {
            onStreamFinished: {
                const key = text.trim();
                if (key !== "") {
                    ShellState.bwSession = key;
                    ShellState.bwTouch();
                    root.mode = "unlocked";
                    root.search();
                } else {
                    root.message = "Wrong password";
                    pwField.input.text = "";
                    pwField.input.forceActiveFocus();
                }
            }
        }
        onExited: (code, st) => {
            unlockProc.password = "";
            root.busy = false;
        }
    }

    Process {
        id: listProc
        command: root.query.trim() === "" ? ["bw", "list", "items", "--nointeraction"] : ["bw", "list", "items", "--search", root.query.trim(), "--nointeraction"]
        environment: ({
                BW_SESSION: ShellState.bwSession
            })
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text);
                    const out = [];
                    for (let i = 0; i < all.length && out.length < 8; i++) {
                        const it = all[i];
                        if (!it.login)
                            continue;
                        out.push({
                            id: it.id,
                            name: it.name || "?",
                            user: it.login.username || "",
                            totp: !!it.login.totp
                        });
                    }
                    root.items = out;
                } catch (e) {
                    // Session expired or the vault was locked elsewhere.
                    ShellState.bwSession = "";
                    root.mode = "locked";
                }
            }
        }
    }

    Process {
        id: copyProc
        environment: ({
                BW_SESSION: ShellState.bwSession
            })
    }

    Timer {
        id: debounce
        interval: 250
        onTriggered: root.search()
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.spaceMd
        spacing: Theme.spaceSm

        Row {
            width: parent.width
            Text {
                width: parent.width - lockChip.width
                anchors.verticalCenter: parent.verticalCenter
                text: "Bitwarden"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                font.bold: true
                color: Theme.fg
            }
            Chip {
                id: lockChip
                visible: root.mode === "unlocked"
                height: 28
                icon: Theme.icons.lock
                label: "Lock"
                onClicked: root.lock()
            }
        }

        // Not installed
        Text {
            visible: root.mode === "missing"
            width: parent.width
            wrapMode: Text.WordWrap
            text: "The Bitwarden command line is not installed. Install it with:  sudo pacman -S bitwarden-cli"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }
        Chip {
            visible: root.mode === "missing"
            label: "Open the Bitwarden app"
            onClicked: {
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/zere-passwords"]);
                ShellState.closeDropdown();
            }
        }

        // First time: log in to the account
        Field {
            id: emailField
            visible: root.mode === "login" && !root.useApiKey
            placeholder: "Email"
            Component.onCompleted: input.text = ShellState.bwEmail
            onAccepted: loginPwField.input.forceActiveFocus()
        }
        Field {
            id: idField
            visible: root.mode === "login" && root.useApiKey
            placeholder: "client_id  (user.xxxxxxxx-…)"
            onAccepted: secretField.input.forceActiveFocus()
        }
        Field {
            id: secretField
            visible: root.mode === "login" && root.useApiKey
            secret: true
            placeholder: "client_secret"
            onAccepted: loginPwField.input.forceActiveFocus()
        }
        Field {
            id: loginPwField
            visible: root.mode === "login"
            secret: true
            placeholder: root.busy ? "Logging in…" : "Master password"
            onAccepted: {
                if (root.useApiKey)
                    root.login();
                else
                    codeField.input.forceActiveFocus();
            }
        }
        Field {
            id: codeField
            visible: root.mode === "login" && !root.useApiKey
            placeholder: "2FA code (authenticator app; leave empty if you have none)"
            onAccepted: root.login()
        }
        Row {
            visible: root.mode === "login"
            spacing: Theme.spaceSm
            Chip {
                label: "Log in"
                onClicked: root.login()
            }
            Chip {
                label: root.useApiKey ? "Use email + 2FA" : "Use API key (no 2FA)"
                onClicked: {
                    root.useApiKey = !root.useApiKey;
                    root.message = "";
                }
            }
        }
        Text {
            visible: root.mode === "login"
            width: parent.width
            wrapMode: Text.WordWrap
            text: (root.useApiKey ? "Get the key in the web vault: Settings > Security > Keys > View API key. " : "The 2FA code is asked only this first time. ") + (ShellState.bitwardenMode === "selfhosted" && ShellState.bitwardenUrl !== "" ? "Server: " + ShellState.bitwardenUrl : "Server: bitwarden.com (EU cloud or your own server: set the URL in Settings > Bar).")
            textFormat: Text.PlainText
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }

        // Master password (already logged in, locked)
        Field {
            id: pwField
            visible: root.mode === "locked"
            secret: true
            placeholder: root.busy ? "Unlocking…" : "Master password"
            onAccepted: {
                root.unlock(input.text);
                input.text = "";
            }
        }
        Text {
            visible: root.message !== ""
            text: root.message
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.error
        }

        // Search + results
        Rectangle {
            visible: root.mode === "unlocked"
            width: parent.width
            height: 40
            radius: Theme.radiusMedium
            color: Theme.surfaceVariant

            TextInput {
                id: searchField
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fg
                clip: true
                focus: root.mode === "unlocked"
                onTextChanged: {
                    root.query = text;
                    debounce.restart();
                }
                Keys.onReturnPressed: {
                    if (root.items.length > 0)
                        root.copy(root.items[0].id, "password");
                }

                Text {
                    visible: searchField.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search…  (Enter copies the first password)"
                    font: searchField.font
                    color: Theme.fgVariant
                }
            }
        }

        Repeater {
            model: root.mode === "unlocked" ? root.items : []

            delegate: Rectangle {
                id: row
                required property var modelData
                width: col.width
                height: 44
                radius: Theme.radiusMedium
                color: rowArea.containsMouse ? Theme.hover : "transparent"

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.copy(row.modelData.id, "password")
                }

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceSm
                    anchors.right: actions.left
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.name
                        textFormat: Text.PlainText
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontNormal
                        color: Theme.fg
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.user
                        textFormat: Text.PlainText
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fgVariant
                    }
                }

                Row {
                    id: actions
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spaceXs
                    Chip {
                        height: 26
                        label: "User"
                        onClicked: root.copy(row.modelData.id, "username")
                    }
                    Chip {
                        height: 26
                        visible: row.modelData.totp
                        label: "2FA"
                        onClicked: root.copy(row.modelData.id, "totp")
                    }
                }
            }
        }

        Text {
            visible: root.mode === "unlocked" && root.items.length === 0
            text: "No matches"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }
    }
}
