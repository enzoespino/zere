// Lock screen content on each monitor. Deliberately simple:
//   - the wallpaper, heavily blurred, under a soft dark scrim
//   - a big clock (and a small date)
//   - NO visible password field: typing anywhere fills animated masking dots
//     in the middle of the screen (they bounce in, shrink out, and shake on a
//     wrong password). Backspace deletes, Enter submits, Escape clears.
//   - bottom-left: the other users of this machine, subtle (click one to switch, like the login screen)
// The PAM logic lives in Session.qml; this file only reports the password
// through the `submit` signal.
import QtQuick
import QtQuick.Effects
import Quickshell
import "../theme"
import "../services"

Rectangle {
    id: root

    property string errorText: ""
    property bool busy: false
    // Name of the monitor this surface covers (selects its wallpaper).
    property string screenName: ""
    // The other login users: [{ user: "alice", id: "2" }, ...]; id is "" when that user has no session yet.
    property var otherUsers: []

    // True while the unlock fade-out runs (set by Session after a correct password).
    property bool fadingOut: false
    // Power menu (SUPER+ESC): only restart and shut down, nothing that gives access to the session.
    property bool powerOpen: false
    property int powerIndex: 0
    readonly property var powerActions: [
        {
            glyph: Theme.icons.restart,
            name: "Restart",
            cmd: ["systemctl", "reboot"]
        },
        {
            glyph: Theme.icons.power,
            name: "Shut down",
            cmd: ["systemctl", "poweroff"]
        }
    ]

    signal submit(string password)
    signal powerAction(var cmd)
    signal switchUser(string user, string id)

    color: "black"

    // The typed password. Keys are captured on this root item, so there is
    // nothing to click or select.
    property string typed: ""
    focus: true

    Keys.onPressed: event => {
        if (root.busy) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape && (event.modifiers & Qt.MetaModifier)) {
            root.powerOpen = !root.powerOpen;
            root.powerIndex = 0;
            event.accepted = true;
            return;
        }
        if (root.powerOpen) {
            // While the menu is open the keys drive it and nothing is typed into the password.
            if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
                root.powerIndex = (root.powerIndex + 1) % root.powerActions.length;
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab)
                root.powerIndex = (root.powerIndex + root.powerActions.length - 1) % root.powerActions.length;
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                root.powerAction(root.powerActions[root.powerIndex].cmd);
            else if (event.key === Qt.Key_Escape)
                root.powerOpen = false;
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.typed !== "") {
                const pw = root.typed;
                root.typed = "";
                root.submit(pw);
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Backspace) {
            root.typed = root.typed.slice(0, -1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            root.typed = "";
            event.accepted = true;
        } else if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            root.typed += event.text;
            event.accepted = true;
        }
    }

    // The blurred wallpaper stays fully opaque the whole time (fading the whole surface shows the compositor's
    // own lock colour behind it: a white/black flash). Only the content (clock, dots, menus) fades in on
    // lock and out on unlock.
    property bool shown: false
    property real contentOpacity: shown && !fadingOut ? 1 : 0
    Component.onCompleted: {
        shown = true;
        root.forceActiveFocus();
    }
    Behavior on contentOpacity {
        NumberAnimation {
            duration: root.fadingOut ? 180 : Theme.animSlow
            easing.type: Easing.OutCubic
        }
    }

    // Solid base under the wallpaper so nothing shows through before it has loaded.
    Rectangle {
        anchors.fill: parent
        color: "#0b0b0b"
    }

    // --- Background: blurred wallpaper ------------------------------------

    Image {
        id: wall
        anchors.fill: parent
        source: {
            const path = ShellState.stillFor(root.screenName);
            return path !== "" ? "file://" + path : "";
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // Only used as the blur source.
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wall
        visible: wall.status === Image.Ready
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.32)
    }

    // --- Clock --------------------------------------------------------------

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Column {
        id: center
        opacity: root.contentOpacity
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.30
        spacing: Theme.spaceSm

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.family: Theme.fontFamily
            font.pixelSize: 128
            font.weight: Font.Light
            color: "#ffffff"
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLarge
            color: Qt.rgba(1, 1, 1, 0.75)
        }
    }

    // --- Password dots (no visible field) --------------------------------------

    // Take the keyboard back once an attempt has finished.
    onBusyChanged: {
        if (!busy)
            root.forceActiveFocus();
    }

    Rectangle {
        id: field
        opacity: root.contentOpacity

        readonly property int length: root.typed.length
        // Dots get closer together as the password gets longer.
        readonly property real step: Math.min(20, (width - 56) / Math.max(1, length))
        // Slot 0 of the dots starts here so the group stays centered.
        readonly property real startX: (width - length * step + (step - 12)) / 2

        // Horizontal offset used by the wrong-password shake.
        property real shakeX: 0

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: shakeX
        anchors.top: center.bottom
        anchors.topMargin: Theme.spaceLg * 2
        width: 320
        height: 56
        // Invisible: only the dots are drawn (no oval, border or hint).
        color: "transparent"

        // One slot per possible character; each dot springs in (with an
        // overshoot) when typed and shrinks away when deleted.
        Repeater {
            model: 32

            delegate: Rectangle {
                id: dot
                required property int index

                readonly property bool present: index < field.length

                width: 12
                height: 12
                radius: 6
                color: "#ffffff"
                anchors.verticalCenter: parent.verticalCenter
                x: field.startX + index * field.step
                scale: present ? 1 : 0
                opacity: root.busy ? 0.5 : 1

                Behavior on x {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    SpringAnimation {
                        spring: 5
                        damping: 0.32
                        epsilon: 0.005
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

    // Shake on a wrong password.
    SequentialAnimation {
        id: shake
        NumberAnimation {
            target: field
            property: "shakeX"
            to: -16
            duration: 50
        }
        NumberAnimation {
            target: field
            property: "shakeX"
            to: 16
            duration: 80
        }
        NumberAnimation {
            target: field
            property: "shakeX"
            to: -10
            duration: 70
        }
        NumberAnimation {
            target: field
            property: "shakeX"
            to: 10
            duration: 70
        }
        NumberAnimation {
            target: field
            property: "shakeX"
            to: 0
            duration: 60
        }
    }

    onErrorTextChanged: {
        if (errorText !== "")
            shake.restart();
    }

    // Small, quiet error line under the dots.
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: field.bottom
        anchors.topMargin: Theme.spaceMd
        text: root.errorText
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSmall
        color: Qt.rgba(1, 1, 1, 0.6)
        opacity: (root.errorText !== "" ? 1 : 0) * root.contentOpacity

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animMedium
            }
        }
    }

    // --- Power menu (SUPER+ESC) -------------------------------------------------

    Row {
        opacity: root.contentOpacity
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spaceLg * 3
        spacing: Theme.spaceMd
        visible: root.powerOpen

        Repeater {
            model: root.powerActions

            delegate: Rectangle {
                id: pb
                required property var modelData
                required property int index
                width: 56
                height: 56
                radius: 28
                color: Qt.rgba(1, 1, 1, root.powerIndex === pb.index ? 0.26 : 0.12)
                border.width: root.powerIndex === pb.index ? 1 : 0
                border.color: Qt.rgba(1, 1, 1, 0.6)

                Text {
                    anchors.centerIn: parent
                    text: pb.modelData.glyph
                    font.family: Theme.fontFamily
                    font.pixelSize: 24
                    color: "#ffffff"
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.powerIndex = pb.index
                    onClicked: root.powerAction(pb.modelData.cmd)
                }
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spaceLg * 2
        visible: root.powerOpen
        text: root.powerActions[root.powerIndex].name
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontNormal
        color: "#ffffff"
    }

    // --- Other users (bottom-left, low-key; same place as in the login screen) -----

    Row {
        id: sessionsRow
        opacity: root.contentOpacity
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: Theme.spaceLg * 2
        anchors.bottomMargin: Theme.spaceLg * 2
        spacing: Theme.spaceMd
        visible: root.otherUsers.length > 0

        Repeater {
            model: root.otherUsers

            delegate: Item {
                id: entry
                required property var modelData

                width: label.implicitWidth
                height: label.implicitHeight
                opacity: entryArea.containsMouse ? 0.95 : 0.45

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.animFast
                    }
                }

                Text {
                    id: label
                    // account glyph + user name
                    text: String.fromCodePoint(0xF0004) + "  " + entry.modelData.user
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: "#ffffff"
                }

                MouseArea {
                    id: entryArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.switchUser(entry.modelData.user, entry.modelData.id)
                }
            }
        }
    }
}
