// Media dropdown (MPRIS): cover art, title/artist, seek bar, transport
// buttons and a player selector when several players are running.
import QtQuick
import Quickshell.Services.Mpris
import "../common"
import "../theme"

Item {
    id: root

    // Explicit choice from the selector; falls back to the automatic pick.
    property var chosen: null

    readonly property var players: Mpris.players.values
    readonly property var player: {
        const list = players;
        if (chosen) {
            for (let i = 0; i < list.length; i++) {
                if (list[i] === chosen)
                    return chosen;
            }
        }
        for (let j = 0; j < list.length; j++) {
            if (list[j].isPlaying)
                return list[j];
        }
        return list.length > 0 ? list[0] : null;
    }
    readonly property bool present: player !== null && player !== undefined
    readonly property bool seekable: present && player.canSeek && player.positionSupported && player.lengthSupported && player.length > 0

    function fmt(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    implicitWidth: 340
    implicitHeight: col.implicitHeight

    // The position is not pushed by the player: ask for it once a second.
    Timer {
        interval: 1000
        repeat: true
        running: root.present && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.spaceMd

        Text {
            text: "Media"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLarge
            font.bold: true
            color: Theme.fg
        }

        Text {
            visible: !root.present
            text: "No player running"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fgVariant
        }

        // Player selector (only with several players).
        Flow {
            visible: root.players.length > 1
            width: col.width
            spacing: Theme.spaceSm

            Repeater {
                model: root.players

                delegate: Chip {
                    required property var modelData
                    label: modelData.identity
                    active: modelData === root.player
                    onClicked: root.chosen = modelData
                }
            }
        }

        Row {
            visible: root.present
            spacing: Theme.spaceMd

            // Cover art
            Rectangle {
                width: 96
                height: 96
                radius: Theme.radiusMedium
                color: Theme.surfaceVariant
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.present ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: col.width - 96 - Theme.spaceMd
                spacing: Theme.spaceXs

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.present ? root.player.trackTitle : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontLarge
                    font.bold: true
                    color: Theme.fg
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.present ? root.player.trackArtist : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fgVariant
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.present ? root.player.trackAlbum : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }
            }
        }

        // Seek bar (only when the player reports position and length).
        Column {
            visible: root.seekable
            width: col.width
            spacing: Theme.spaceXs

            Slider {
                width: parent.width
                value: root.seekable ? root.player.position / root.player.length : 0
                onMoved: v => {
                    if (root.seekable)
                        root.player.position = v * root.player.length;
                }
            }

            Row {
                width: parent.width

                Text {
                    width: parent.width / 2
                    text: root.seekable ? root.fmt(root.player.position) : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }
                Text {
                    width: parent.width / 2
                    horizontalAlignment: Text.AlignRight
                    text: root.seekable ? root.fmt(root.player.length) : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }
            }
        }

        // Transport buttons
        Row {
            visible: root.present
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spaceMd

            Chip {
                width: 56
                icon: String.fromCodePoint(0xF04AE)
                onClicked: {
                    if (root.present && root.player.canGoPrevious)
                        root.player.previous();
                }
            }
            Chip {
                width: 72
                active: root.present && root.player.isPlaying
                icon: root.present && root.player.isPlaying ? String.fromCodePoint(0xF03E4) : String.fromCodePoint(0xF040A)
                onClicked: {
                    if (root.present && root.player.canTogglePlaying)
                        root.player.togglePlaying();
                }
            }
            Chip {
                width: 56
                icon: String.fromCodePoint(0xF04AD)
                onClicked: {
                    if (root.present && root.player.canGoNext)
                        root.player.next();
                }
            }
        }
    }
}
