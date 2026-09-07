// Media widget (MPRIS): note icon + "Artist – Title" of the active player.
// Content only: the bar wraps it in a BarItem that opens the "media"
// dropdown on click and calls toggle() on middle click.
// `present` is false when no player exists (the bar hides the item).
import QtQuick
import Quickshell.Services.Mpris
import "../theme"

Item {
    id: root

    // The player that is playing, or the first one available.
    readonly property var player: {
        const list = Mpris.players.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }
    readonly property bool present: player !== null && player !== undefined
    readonly property string title: present ? player.trackTitle : ""
    readonly property string artist: present ? player.trackArtist : ""
    readonly property string label: artist !== "" && title !== "" ? artist + " – " + title : (title !== "" ? title : (present ? player.identity : ""))

    function toggle() {
        if (present && player.canTogglePlaying)
            player.togglePlaying();
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row
        spacing: Theme.spaceSm

        BarText {
            anchors.verticalCenter: parent.verticalCenter
            // music note while playing, pause glyph otherwise
            text: root.present && root.player.isPlaying ? String.fromCodePoint(0xF075A) : String.fromCodePoint(0xF03E4)
            font.pixelSize: Theme.barFontIcon
        }

        BarText {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            elide: Text.ElideRight
            text: root.label
        }
    }
}
