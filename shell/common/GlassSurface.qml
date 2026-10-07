// Panel surface, by material (Theme.style). Colors/alphas come from theme.json:
//   frostedLight / frosted / frostedDeep   translucent fill over Hyprland's blur,
//                                          hairline border, no highlights.
//   paperLight / paper                     opaque fill, `line` border and a hard
//                                          3 px bottom shadow, no blur.
import QtQuick
import "../theme"

Item {
    id: root

    property real radius: Theme.radiusLarge
    // Plain fill (compat with code that sets color/border on a Rectangle).
    property alias color: face.color
    property alias border: face.border

    // Hard bottom shadow (paper only).
    property bool shadow: Theme.paper
    Rectangle {
        visible: root.shadow
        x: 0
        y: 3
        width: parent.width
        height: parent.height
        radius: root.radius
        color: Theme.isLight ? Qt.alpha("#000000", 0.14) : Qt.alpha("#000000", 0.55)
    }

    Rectangle {
        id: face
        anchors.fill: parent
        radius: root.radius
        color: Theme.panelBackground
        border.width: 1
        border.color: Theme.panelBorder
    }
}
