// Notification popups at the top right. The server lives in
// services/NotifStore.qml and the notification center is a bar dropdown
// (notifications/NotificationCenter.qml). "Do not disturb" hides the popups.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../common"
import "../theme"
import "../services"

Scope {
    id: root

    // Number of notifications still shown as popups (controls the window).
    property int poppedCount: 0

    IpcHandler {
        target: "notifications"

        function toggleDnd(): void {
            ShellState.setDnd(!ShellState.dnd);
        }
        function clear(): void {
            NotifStore.clearAll();
        }
    }

    // --- Popups ----------------------------------------------------------

    PanelWindow {
        id: popups

        screen: ShellState.focusedScreen
        visible: root.poppedCount > 0 && !ShellState.dnd

        anchors {
            top: true
            right: true
        }
        margins {
            top: Theme.barHeight + Theme.barMarginTop * 2
            right: Theme.barMarginSide
        }
        implicitWidth: 380
        implicitHeight: column.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "zere-notifications"

        Column {
            id: column
            width: parent.width
            spacing: Theme.spaceSm

            Repeater {
                model: NotifStore.list

                delegate: Item {
                    id: wrap
                    required property var modelData

                    property bool popped: true

                    visible: popped
                    width: column.width
                    height: popped ? card.implicitHeight : 0

                    onPoppedChanged: root.poppedCount += popped ? 1 : -1
                    Component.onCompleted: root.poppedCount += 1
                    Component.onDestruction: {
                        if (popped)
                            root.poppedCount -= 1;
                    }

                    // Slide-in: 0 -> 1 with ease-out, driving offset and opacity.
                    property real enter: 0
                    NumberAnimation on enter {
                        from: 0
                        to: 1
                        duration: Theme.animSlow
                        easing.type: Easing.OutCubic
                    }

                    NotificationCard {
                        id: card
                        x: (1 - wrap.enter) * 48
                        opacity: wrap.enter
                        width: parent.width
                        notification: wrap.modelData
                        popup: true
                        onHidePopup: wrap.popped = false
                    }
                }
            }
        }
    }
}
