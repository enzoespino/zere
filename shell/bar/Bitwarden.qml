// Bitwarden button for the bar (Settings > Bar): click opens the quick-access dropdown (master password,
// search, copy). Right click opens the desktop app (zere-passwords) or, self-hosted, your own web vault.
import QtQuick
import Quickshell
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 28
    implicitHeight: 28
    opacity: area.containsMouse ? 1.0 : 0.78
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    Text {
        anchors.centerIn: parent
        text: String.fromCodePoint(0xF0306)   // key
        font.family: Theme.fontFamily
        font.weight: Theme.barWeight
        font.pixelSize: Theme.barFontIcon
        color: Theme.barText
        style: Text.Outline
        styleColor: Theme.barTextOutline
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Quick access dropdown (needs the `bw` CLI; it explains how to get it otherwise).
        // Right click opens the full app, or your self-hosted web vault.
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                if (ShellState.bitwardenMode === "selfhosted" && ShellState.bitwardenUrl !== "")
                    Quickshell.execDetached(["xdg-open", ShellState.bitwardenUrl]);
                else
                    Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/zere-passwords"]);
            } else {
                ShellState.toggleDropdown("bitwarden", root.mapToItem(null, root.width / 2, 0).x + Theme.barMarginSide);
            }
        }
    }
}
