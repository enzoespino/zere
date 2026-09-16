pragma Singleton

// Minimal fixed theme for the greeter. It runs as the `greeter` user before
// any session exists, so it cannot read a user's wallpaper or palette.
// (Named GreeterTheme to avoid clashing with the shell's own Theme.)
import QtQuick
import Quickshell

Singleton {
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property color text: "#ffffff"
    readonly property color textDim: Qt.rgba(1, 1, 1, 0.65)
    readonly property color error: "#f2b8b5"
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.35)
    readonly property color field: Qt.rgba(1, 1, 1, 0.10)
    readonly property color fieldBorder: Qt.rgba(1, 1, 1, 0.28)
    readonly property int radius: 20
}
