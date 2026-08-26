// Clickable bar entry. Hover feedback is minimal: the content fades from
// slightly dimmed to fully opaque (no background shape).
// With `dropdown` set, a click toggles that dropdown under the bar,
// centered below this item. Content goes inside as children.
import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: root

    property string dropdown: ""
    readonly property bool opened: dropdown !== "" && ShellState.dropdown === dropdown
    readonly property alias hovered: area.containsMouse

    default property alias content: holder.data

    signal clicked
    signal middleClicked
    signal wheelScrolled(var wheel)

    implicitWidth: holder.width + Theme.spaceXs * 2
    implicitHeight: Theme.barHeight - 4
    color: "transparent"

    opacity: area.pressed ? 0.6 : ((opened || area.containsMouse) ? 1.0 : 0.78)

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    Item {
        id: holder
        x: Theme.spaceXs
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton

        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                root.middleClicked();
                return;
            }
            if (root.dropdown !== "") {
                // The bar window starts barMarginSide pixels from the screen edge.
                const x = Theme.barMarginSide + root.mapToItem(null, root.width / 2, 0).x;
                ShellState.toggleDropdown(root.dropdown, x);
            }
            root.clicked();
        }

        onWheel: wheel => root.wheelScrolled(wheel)
    }
}
