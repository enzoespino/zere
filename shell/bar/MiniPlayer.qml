// Minimal media controller for the bar: shown only while Spotify (MPRIS)
// has a track, between the workspaces and the date. Previous / play-pause /
// next and the track title (click on the title opens the media dropdown).
import QtQuick
import Quickshell.Services.Mpris
import "../theme"

Item {
    id: root

    // The Spotify player, if any (matched by name).
    readonly property var player: {
        const list = Mpris.players.values;
        for (let i = 0; i < list.length; i++) {
            const id = ((list[i].identity || "") + " " + (list[i].desktopEntry || "") + " " + (list[i].dbusName || "")).toLowerCase();
            if (id.indexOf("spotify") !== -1)
                return list[i];
        }
        return null;
    }
    readonly property bool present: player !== null && player !== undefined && (player.isPlaying || (player.trackTitle || "") !== "")
    readonly property bool playing: present && player.isPlaying
    readonly property string title: present ? (player.trackTitle || "") : ""
    readonly property string artist: present ? (player.trackArtist || "") : ""

    visible: present
    implicitWidth: present ? row.implicitWidth : 0
    implicitHeight: Theme.barHeight - 4

    component Btn: Item {
        id: btn
        property string glyph: ""
        signal activated
        width: 22
        height: 22
        opacity: btnArea.pressed ? 0.5 : (btnArea.containsMouse ? 1.0 : 0.75)
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animFast
            }
        }
        BarText {
            anchors.centerIn: parent
            text: btn.glyph
            font.pixelSize: Theme.barFontIcon
        }
        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.activated()
        }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceXs

        Btn {
            glyph: String.fromCodePoint(0xF04AE) // skip-previous
            onActivated: {
                if (root.player && root.player.canGoPrevious)
                    root.player.previous();
            }
        }
        Btn {
            glyph: root.playing ? String.fromCodePoint(0xF03E4) : String.fromCodePoint(0xF040A)
            onActivated: {
                if (root.player && root.player.canTogglePlaying)
                    root.player.togglePlaying();
            }
        }
        Btn {
            glyph: String.fromCodePoint(0xF04AD) // skip-next
            onActivated: {
                if (root.player && root.player.canGoNext)
                    root.player.next();
            }
        }

        BarItem {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.title !== ""
            dropdown: "media"

            BarText {
                width: Math.min(implicitWidth, 180)
                elide: Text.ElideRight
                font.pixelSize: Theme.barFontSmall
                text: root.artist !== "" ? root.artist + " – " + root.title : root.title
                textFormat: Text.PlainText
            }
        }
    }
}
