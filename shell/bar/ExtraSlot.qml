// Slot for a toggle "extra" next to the clock (do not disturb, keep awake,
// night light...). Omarchy-style and deliberately static: nothing slides or
// resizes, so the hover area is stable and easy to click.
//   - active:    always fully visible
//   - reveal:    (pointer over the clock group) inactive extras fade in dimmed
//   - otherwise: no width at all (`reserve` = it may take width while revealed),
//     so active extras always hug the clock
// Opacity and width animate quickly.
import QtQuick
import "../theme"

Item {
    id: root

    property bool active: false
    property bool reveal: false
    // May take width while revealed (inactive extras appear on hover).
    property bool reserve: true
    // False removes the slot completely (feature unavailable).
    property bool present: true

    default property alias content: holder.data

    readonly property real slotWidth: Math.max(28, holder.childrenRect.width) + Theme.spaceXs

    width: !present ? 0 : ((active || (reserve && reveal)) ? slotWidth : 0)
    height: Math.max(1, holder.childrenRect.height)
    opacity: !present ? 0.0 : (active ? 1.0 : (reveal ? 0.35 : 0.0))
    // An invisible slot must not catch clicks.
    enabled: opacity > 0.05

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }
    Behavior on width {
        NumberAnimation {
            duration: Theme.animFast
            easing.type: Easing.OutCubic
        }
    }
    clip: true

    Item {
        id: holder
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
