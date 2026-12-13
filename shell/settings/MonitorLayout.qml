// The monitor map of Settings > Monitors: every screen is a tile you can drag, like Windows' display settings.
// While dragging, a ghost shows where the screen will land: glued to the side of the nearest screen, never
// overlapping (the maths is in monitorSnap.js). Click a tile to select it. The page decides what to do with
// `moved` (it saves the layout); this component only draws and reports.
import QtQuick
import "../theme"
import "monitorSnap.js" as Snap

Rectangle {
    id: root

    // [{name, x, y, lw, lh, mode}] in logical pixels, as the page keeps them.
    property var monitors: []
    property string selected: ""
    property string primary: ""
    signal picked(string name)
    signal moved(string name, int x, int y)

    radius: Theme.radiusMedium
    color: Theme.surfaceVariant
    clip: true

    readonly property var rects: monitors.map(m => ({
                name: m.name,
                x: m.x,
                y: m.y,
                w: m.lw,
                h: m.lh
            }))

    // Visible area in layout pixels: all the screens plus a margin to drag them out into.
    readonly property real minX: rects.length ? Math.min.apply(null, rects.map(r => r.x)) : 0
    readonly property real minY: rects.length ? Math.min.apply(null, rects.map(r => r.y)) : 0
    readonly property real maxX: rects.length ? Math.max.apply(null, rects.map(r => r.x + r.w)) : 1920
    readonly property real maxY: rects.length ? Math.max.apply(null, rects.map(r => r.y + r.h)) : 1080
    readonly property real pad: Math.max(maxX - minX, maxY - minY) * 0.35
    readonly property real bx: minX - pad
    readonly property real by: minY - pad
    readonly property real k: Math.min(width / Math.max(1, maxX - minX + pad * 2), height / Math.max(1, maxY - minY + pad * 2))
    // Centered in the box.
    readonly property real ox: (width - (maxX - minX + pad * 2) * k) / 2
    readonly property real oy: (height - (maxY - minY + pad * 2) * k) / 2

    // Drag state (layout pixels).
    property string dragName: ""
    property real dragX: 0
    property real dragY: 0
    property var ghost: ({ x: 0, y: 0 })

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spaceSm
        visible: root.monitors.length > 1
        text: "Drag a screen to place it. Click one to edit it."
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSmall
        color: Theme.fgVariant
    }

    // Where the dragged screen will land.
    Rectangle {
        visible: root.dragName !== ""
        readonly property var m: root.monitors.find(e => e.name === root.dragName)
        x: root.ox + (root.ghost.x - root.bx) * root.k
        y: root.oy + (root.ghost.y - root.by) * root.k
        width: m ? m.lw * root.k : 0
        height: m ? m.lh * root.k : 0
        radius: 8
        color: Qt.alpha(Theme.primary, 0.12)
        border.width: 2
        border.color: Qt.alpha(Theme.primary, 0.7)
    }

    Repeater {
        model: root.monitors

        delegate: Rectangle {
            id: tile
            required property var modelData
            required property int index
            readonly property bool sel: root.selected === modelData.name
            readonly property bool dragging: root.dragName === modelData.name

            x: root.ox + ((dragging ? root.dragX : modelData.x) - root.bx) * root.k
            y: root.oy + ((dragging ? root.dragY : modelData.y) - root.by) * root.k
            width: modelData.lw * root.k
            height: modelData.lh * root.k
            z: dragging ? 10 : (sel ? 2 : 1)
            radius: 8
            color: sel ? Theme.selectFill : Theme.surface
            border.width: sel ? 2 : 1
            border.color: sel ? Theme.selectBorder : Theme.outline
            opacity: dragging ? 0.85 : 1.0

            Behavior on x {
                enabled: !tile.dragging
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                enabled: !tile.dragging
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            // Number, like Windows' "Identify".
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 8
                width: 24
                height: 24
                radius: 12
                color: tile.sel ? Theme.selectBorder : Qt.alpha(Theme.fg, 0.16)
                Text {
                    anchors.centerIn: parent
                    text: tile.index + 1
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    font.bold: true
                    color: tile.sel ? Theme.selectFill : Theme.fg
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.modelData.name + (root.primary === tile.modelData.name ? "  ★" : "")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    font.bold: true
                    color: tile.sel ? Theme.selectText : Theme.fg
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.modelData.mode
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: tile.sel ? Theme.selectText : Theme.fgVariant
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real startX: 0
                property real startY: 0
                property real tileX: 0
                property real tileY: 0

                onPressed: mouse => {
                    root.picked(tile.modelData.name);
                    const p = mapToItem(root, mouse.x, mouse.y);
                    startX = p.x;
                    startY = p.y;
                    tileX = tile.modelData.x;
                    tileY = tile.modelData.y;
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return;
                    const p = mapToItem(root, mouse.x, mouse.y);
                    if (root.dragName === "" && Math.abs(p.x - startX) + Math.abs(p.y - startY) < 6)
                        return;
                    root.dragName = tile.modelData.name;
                    root.dragX = tileX + (p.x - startX) / root.k;
                    root.dragY = tileY + (p.y - startY) / root.k;
                    root.ghost = Snap.snap(root.rects, tile.modelData.name, root.dragX, root.dragY, 40);
                }
                onReleased: {
                    if (root.dragName === tile.modelData.name) {
                        const g = root.ghost;
                        root.dragName = "";
                        if (g.x !== tile.modelData.x || g.y !== tile.modelData.y)
                            root.moved(tile.modelData.name, g.x, g.y);
                    }
                }
                onCanceled: root.dragName = ""
            }
        }
    }
}
