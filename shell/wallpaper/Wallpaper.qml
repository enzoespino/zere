// Wallpaper: one window on the Background layer per monitor, each showing its
// own wallpaper (ShellState.wallpaperFor). With no image configured, a
// gradient of the primary color is shown.
// For video wallpapers mpvpaper owns the background, so this window hides
// itself (unless mpvpaper failed: then a still frame is shown).
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: Theme.surface
        visible: !ShellState.isVideoFor(modelData.name) || ShellState.videoFailed

        // Painted: the picture is loaded, or there is nothing to load (gradient) or mpvpaper owns the background.
        readonly property bool drawn: !win.visible || win.wanted === "" || back.status === Image.Ready
        onDrawnChanged: ShellState.setWallDrawn(modelData.name, drawn)
        Component.onCompleted: ShellState.setWallDrawn(modelData.name, drawn)

        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "zere-wallpaper"

        Rectangle {
            anchors.fill: parent
            visible: back.status !== Image.Ready && front.status !== Image.Ready
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.alpha(Theme.primary, 0.28)
                }
                GradientStop {
                    position: 1.0
                    color: Theme.surface
                }
            }
        }

        // Smooth change: the new image fades in over the previous one. `back`
        // holds what was on screen, `front` loads the new source and fades in;
        // when it is ready `back` takes over silently.
        readonly property string wanted: ShellState.stillFor(modelData.name) !== "" ? "file://" + ShellState.stillFor(modelData.name) : ""

        Image {
            id: back
            anchors.fill: parent
            cache: false
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            onStatusChanged: if (status === Image.Ready && front.opacity > 0 && source === front.source)
                front.opacity = 0
        }

        Image {
            id: front
            anchors.fill: parent
            source: win.wanted
            cache: false
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0

            NumberAnimation {
                id: fade
                target: front
                property: "opacity"
                from: 0
                to: 1
                duration: 700
                easing.type: Easing.InOutQuad
                // `back` takes over; `front` is hidden only once `back` has
                // loaded the same image (no flash).
                onFinished: back.source = front.source
            }

            onStatusChanged: {
                if (status === Image.Ready) {
                    if (back.status === Image.Ready && back.source !== source)
                        fade.restart();
                    else {
                        // First image (or the same one): no fade needed.
                        back.source = source;
                    }
                }
            }
        }
    }
}
