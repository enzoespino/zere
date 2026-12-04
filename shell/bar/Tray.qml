// System tray (StatusNotifier). Left click activates,
// middle click secondary-activates, right click opens the menu.
import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../theme"

Row {
    id: root

    // The PanelWindow the tray is drawn in; the menu needs it.
    property var window: null

    spacing: Theme.spaceSm

    Repeater {
        model: SystemTray.items

        Item {
            id: entry
            required property var modelData

            // The Spotify app puts its own icon in the tray; the bar already has the
            // mini player, so that icon is hidden (hidden items take no space in the Row).
            visible: !/spotify/i.test(String(modelData.id) + " " + String(modelData.title))

            implicitWidth: 18
            implicitHeight: 18

            IconImage {
                anchors.fill: parent
                source: entry.modelData.icon
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor

                function openMenu() {
                    if (!entry.modelData.hasMenu || !root.window)
                        return;
                    const p = entry.mapToItem(null, 0, entry.height);
                    entry.modelData.display(root.window, p.x, p.y);
                }

                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) {
                        if (entry.modelData.onlyMenu)
                            openMenu();
                        else
                            entry.modelData.activate();
                    } else if (mouse.button === Qt.MiddleButton) {
                        entry.modelData.secondaryActivate();
                    } else {
                        openMenu();
                    }
                }
            }
        }
    }
}
