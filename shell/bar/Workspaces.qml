// Workspaces, Omarchy style: only workspaces that hold windows (plus the ones
// currently shown on a screen) appear. The one focused on this bar's monitor
// is a small square instead of a number; workspaces that are not visible on
// any screen are drawn more transparent. Click to switch.
// Hovering the numbers expands each workspace to the right with the icons of
// its apps ("1 app app | 2 app app"), same transparency, no panel; click an
// icon to jump to that window. Nothing extra is shown otherwise.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"

Row {
    id: root

    property var screen: null
    readonly property var hyprMonitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property int focusedId: hyprMonitor && hyprMonitor.activeWorkspace ? hyprMonitor.activeWorkspace.id : -1

    // Hover state with a short delay when leaving, so the row does not flicker.
    property bool expanded: false
    HoverHandler {
        id: rowHover
        onHoveredChanged: {
            if (hovered) {
                leaveTimer.stop();
                root.expanded = true;
            } else {
                leaveTimer.restart();
            }
        }
    }
    Timer {
        id: leaveTimer
        interval: 160
        onTriggered: root.expanded = false
    }

    // Workspace ids to show, ascending. Special workspaces (id <= 0) are hidden.
    readonly property var ids: {
        const out = [];
        const list = Hyprland.workspaces.values;
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w.id <= 0)
                continue;
            const n = w.toplevels ? w.toplevels.values.length : 1;
            if (n > 0 || w.active || w.id === root.focusedId)
                out.push(w.id);
        }
        out.sort((a, b) => a - b);
        return out;
    }

    function workspaceFor(id) {
        const list = Hyprland.workspaces.values;
        for (let i = 0; i < list.length; i++)
            if (list[i].id === id)
                return list[i];
        return null;
    }

    // Windows of a workspace: [{address, cls, icon}]
    function windowsOf(id) {
        const out = [];
        const list = Hyprland.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t.workspace || t.workspace.id !== id)
                continue;
            const cls = t.lastIpcObject && t.lastIpcObject.class ? t.lastIpcObject.class : "";
            let icon = "application-x-executable";
            const de = cls !== "" ? DesktopEntries.heuristicLookup(cls) : null;
            if (de && de.icon)
                icon = de.icon;
            else if (cls !== "")
                icon = cls.toLowerCase();
            out.push({
                address: t.address,
                icon: icon
            });
        }
        return out;
    }

    spacing: Theme.spaceXs

    Repeater {
        model: root.ids

        Row {
            id: entry
            required property int modelData
            required property int index

            readonly property var ws: root.workspaceFor(modelData)
            readonly property bool focused: modelData === root.focusedId
            // Visible on some screen (this one or another monitor).
            readonly property bool shown: ws ? ws.active : false
            readonly property bool urgent: ws ? ws.urgent : false
            readonly property var wins: root.windowsOf(modelData)

            spacing: 2

            // Same transparency for the number and its icons.
            opacity: urgent || focused || shown ? 1.0 : 0.45
            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
            }

            Item {
                id: cell
                implicitWidth: entry.focused ? 30 : 18
                implicitHeight: 26
                anchors.verticalCenter: parent.verticalCenter

                // Focused workspace: a longer rounded bar. Others: small rounded squares.
                Rectangle {
                    anchors.centerIn: parent
                    width: entry.focused ? 20 : 8
                    height: 8
                    radius: entry.focused ? 4 : 3
                    color: entry.urgent ? Theme.error : Theme.barText
                    Behavior on width {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch("workspace " + entry.modelData)
                }
            }

            // App icons: grow to the right while hovering.
            Item {
                id: iconBox
                anchors.verticalCenter: parent.verticalCenter
                height: 22
                clip: true
                width: root.expanded ? iconRow.implicitWidth : 0
                visible: width > 0.5
                Behavior on width {
                    NumberAnimation { duration: Theme.animFast + 60; easing.type: Easing.OutCubic }
                }

                Row {
                    id: iconRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: entry.wins

                        IconImage {
                            required property var modelData
                            width: 16
                            height: 16
                            source: Quickshell.iconPath(modelData.icon, "application-x-executable")

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.dispatch("focuswindow address:0x" + parent.modelData.address)
                            }
                        }
                    }
                }
            }

            // Separator between workspaces (only while expanded).
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                visible: iconBox.visible && entry.index < root.ids.length - 1
                text: "|"
                opacity: 0.35
                font.pixelSize: Theme.barFontSmall
            }
        }
    }
}
