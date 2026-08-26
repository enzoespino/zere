// Project mark (the Zere eye), used on the focused workspace. SVG from
// shell/assets/brand; white or black depending on the bar text color.
import QtQuick
import "../theme"

Item {
    id: root

    // Kept for compatibility with callers that tint it; the SVG picks white/black.
    property color tint: Theme.barText

    width: 22
    height: 12

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("../assets/brand/mark-" + (Theme.barTextDark ? "black" : "white") + ".svg")
        sourceSize.width: 88
        sourceSize.height: 46
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }
}
