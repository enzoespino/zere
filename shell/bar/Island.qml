// One dark rounded island of the "notch" bar style. It hangs from the top edge: its top corners sit above
// the window and are clipped, so only the bottom corners show. The parent decides the x position and width.
import QtQuick
import "../theme"

Rectangle {
    id: root

    property bool shown: false

    visible: shown && width > Theme.spaceMd * 2
    y: -Theme.notchRadius
    height: parent.height + Theme.notchRadius
    radius: Theme.notchRadius
    color: Theme.notchBackground
}
