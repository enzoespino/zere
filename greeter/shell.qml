// Project Zere · greeter entry point.
//
// Launched by greetd inside the `cage` kiosk compositor:
//   cage -s -- quickshell -p /usr/share/zere-greeter/shell.qml
// cage shows ONE toplevel fullscreen across all monitors (one big window). So this window is laid out by
// hand: the login (clock, password, power buttons) sits on the main monitor, the others show only the
// dimmed wallpaper. The main monitor is the one with the most pixels (leftmost wins a tie).
import QtQuick
import Quickshell

ShellRoot {
    FloatingWindow {
        id: win
        visible: true
        color: "#000000"

        readonly property var screens: Quickshell.screens
        // Bounding box of all monitors, in layout coordinates.
        readonly property int minX: {
            let m = 0;
            for (let i = 0; i < screens.length; i++)
                m = i === 0 ? screens[i].x : Math.min(m, screens[i].x);
            return m;
        }
        readonly property int minY: {
            let m = 0;
            for (let i = 0; i < screens.length; i++)
                m = i === 0 ? screens[i].y : Math.min(m, screens[i].y);
            return m;
        }
        readonly property int maxX: {
            let m = 1280;
            for (let i = 0; i < screens.length; i++)
                m = i === 0 ? screens[i].x + screens[i].width : Math.max(m, screens[i].x + screens[i].width);
            return m;
        }
        readonly property int maxY: {
            let m = 720;
            for (let i = 0; i < screens.length; i++)
                m = i === 0 ? screens[i].y + screens[i].height : Math.max(m, screens[i].y + screens[i].height);
            return m;
        }
        readonly property var primary: {
            let best = null;
            for (let i = 0; i < screens.length; i++) {
                const s = screens[i];
                if (best === null || s.width * s.height > best.width * best.height || (s.width * s.height === best.width * best.height && s.x < best.x))
                    best = s;
            }
            return best;
        }

        implicitWidth: maxX - minX
        implicitHeight: maxY - minY

        // Other monitors: just the wallpaper under a dark layer.
        Repeater {
            model: win.screens

            delegate: Item {
                required property var modelData
                visible: modelData !== win.primary
                x: modelData.x - win.minX
                y: modelData.y - win.minY
                width: modelData.width
                height: modelData.height

                Image {
                    anchors.fill: parent
                    source: "file:///usr/share/zere-greeter/wallpaper.jpg"
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Rectangle {
                    anchors.fill: parent
                    color: "#99000000"
                }
            }
        }

        Greeter {
            id: greeter
            x: win.primary ? win.primary.x - win.minX : 0
            y: win.primary ? win.primary.y - win.minY : 0
            width: win.primary ? win.primary.width : win.maxX - win.minX
            height: win.primary ? win.primary.height : win.maxY - win.minY
        }
    }
}
