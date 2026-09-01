// Application launcher (SUPER+SPACE).
//
// Empty query: a search field plus a grid of pinned apps (3, 6 or 9 tiles, Settings > General), nothing else.
// Typing: the grid fades out and a results list (best match first) appears
// below the field. Clearing the query brings the grid back.
//
// Keys: arrows move (grid or list), Enter launches, Shift+Enter pins/unpins
// the selected result, Escape closes. Mouse: click launches, right-click
// pins a result or unpins a grid tile.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../common"
import "../services"
import "../theme"

Scope {
    id: root

    property bool open: false

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.open = !root.open;
        }
        function show(): void {
            root.open = true;
        }
        function hide(): void {
            root.open = false;
        }
    }

    // True if the letters of needle appear in order inside text.
    function subsequence(needle, text) {
        let j = 0;
        for (let i = 0; i < text.length && j < needle.length; i++) {
            if (text[i] === needle[j])
                j++;
        }
        return j === needle.length;
    }

    // Returns the matching entries, best first (max 40).
    function search(q) {
        const apps = DesktopEntries.applications.values;
        const needle = q.trim().toLowerCase();
        if (needle === "")
            return [];
        const out = [];
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i];
            const name = (a.name || "").toLowerCase();
            const extra = ((a.genericName || "") + " " + (a.comment || "") + " " + (a.keywords || []).join(" ")).toLowerCase();
            let score = 0;
            if (name.startsWith(needle))
                score = 4;
            else if (name.indexOf(needle) >= 0)
                score = 3;
            else if (extra.indexOf(needle) >= 0)
                score = 2;
            else if (needle.length >= 2 && subsequence(needle, name))
                score = 1;
            if (score > 0)
                out.push({
                    entry: a,
                    score: score,
                    name: name
                });
        }
        out.sort((x, y) => (y.score - x.score) || x.name.localeCompare(y.name));
        return out.slice(0, 40).map(o => o.entry);
    }

    function launch(entry) {
        if (!entry)
            return;
        if (entry.runInTerminal)
            Quickshell.execDetached([Quickshell.env("ZERE_TERMINAL") || "ghostty", "-e"].concat(entry.command));
        else
            entry.execute();
        root.open = false;
    }

    OverlayPanel {
        id: panel

        // Layout constants
        readonly property int fieldTop: Theme.spaceMd
        readonly property int fieldHeight: 44
        readonly property int bodyTop: 64
        readonly property int tileHeight: 72
        readonly property int tileSpacing: 8
        readonly property int gridRows: Math.max(1, Math.floor(ShellState.launcherSlots / 3))
        readonly property int gridHeight: tileHeight * gridRows + tileSpacing * (gridRows - 1)

        property string query: ""
        property int selected: 0
        property int gridIndex: 0
        property string notice: ""

        readonly property bool gridMode: query.trim() === ""
        readonly property var results: root.search(query)

        // Pinned entries in pin order (ids that no longer exist are skipped).
        // The dependency on applications.values re-evaluates this when the
        // application list finishes loading.
        readonly property var pinnedEntries: {
            const loaded = DesktopEntries.applications.values.length;
            const out = [];
            const ids = ShellState.pinned;
            for (let i = 0; i < ids.length; i++) {
                const e = loaded >= 0 ? DesktopEntries.byId(ids[i]) : null;
                if (e && out.length < ShellState.launcherSlots)
                    out.push(e);
            }
            return out;
        }

        open: root.open
        panelWidth: 440
        panelHeight: {
            if (gridMode)
                return bodyTop + (pinnedEntries.length > 0 ? gridHeight : 36) + Theme.spaceMd;
            return bodyTop + (results.length > 0 ? Math.min(results.length, 8) * 52 + Theme.spaceMd : 0);
        }
        onDismissed: root.open = false

        Behavior on panelHeight {
            NumberAnimation {
                duration: Theme.animMedium
                easing.type: Easing.OutCubic
            }
        }

        onVisibleChanged: {
            if (visible) {
                query = "";
                selected = 0;
                gridIndex = 0;
                notice = "";
                field.text = "";
                field.forceActiveFocus();
            }
        }

        onSelectedChanged: list.positionViewAtIndex(selected, ListView.Contain)

        Timer {
            id: noticeTimer
            interval: 1800
            onTriggered: panel.notice = ""
        }

        function flash(msg) {
            notice = msg;
            noticeTimer.restart();
        }

        // Pin or unpin a desktop entry, reporting when the grid is full.
        function togglePin(entry) {
            if (!entry)
                return;
            if (!ShellState.togglePin(entry.id))
                flash("Grid is full (" + ShellState.maxPinned + ")");
        }

        function moveGrid(dx, dy) {
            const n = Math.max(panel.pinnedEntries.length, 1);
            let col = gridIndex % 3;
            let row = Math.floor(gridIndex / 3);
            col = Math.max(0, Math.min(2, col + dx));
            row = Math.max(0, Math.min(panel.gridRows - 1, row + dy));
            // Stay on an existing tile.
            gridIndex = Math.min(row * 3 + col, n - 1);
        }

        Rectangle {
            id: searchBox
            x: Theme.spaceMd
            y: panel.fieldTop
            width: parent.width - Theme.spaceMd * 2
            height: panel.fieldHeight
            radius: Theme.radiusMedium
            // Same background as the menu: just a field.
            color: "transparent"

            Text {
                id: glyph
                anchors.left: parent.left
                anchors.leftMargin: Theme.spaceMd
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.icons.search
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontIcon
                color: Theme.fgVariant
            }

            // Short message on the right (e.g. "Grid is full (9)").
            Text {
                id: noticeLabel
                anchors.right: parent.right
                anchors.rightMargin: Theme.spaceMd
                anchors.verticalCenter: parent.verticalCenter
                text: panel.notice
                visible: panel.notice !== ""
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.error
            }

            TextInput {
                id: field
                anchors.left: glyph.right
                anchors.leftMargin: Theme.spaceSm
                anchors.right: noticeLabel.visible ? noticeLabel.left : parent.right
                anchors.rightMargin: Theme.spaceMd
                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLarge
                color: Theme.fg
                selectionColor: Theme.primary
                selectedTextColor: Theme.primaryText
                clip: true

                onTextChanged: {
                    panel.query = text;
                    panel.selected = 0;
                    panel.gridIndex = 0;
                }

                // Arrows drive the grid when the query is empty, the list otherwise.
                Keys.onDownPressed: {
                    if (panel.gridMode)
                        panel.moveGrid(0, 1);
                    else
                        panel.selected = Math.min(panel.selected + 1, panel.results.length - 1);
                }
                Keys.onUpPressed: {
                    if (panel.gridMode)
                        panel.moveGrid(0, -1);
                    else
                        panel.selected = Math.max(panel.selected - 1, 0);
                }
                Keys.onLeftPressed: event => {
                    if (panel.gridMode)
                        panel.moveGrid(-1, 0);
                    else
                        event.accepted = false;
                }
                Keys.onRightPressed: event => {
                    if (panel.gridMode)
                        panel.moveGrid(1, 0);
                    else
                        event.accepted = false;
                }
                Keys.onReturnPressed: event => accept(event)
                Keys.onEnterPressed: event => accept(event)

                function accept(event) {
                    const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                    if (panel.gridMode) {
                        const e = panel.pinnedEntries[panel.gridIndex];
                        if (shift)
                            panel.togglePin(e);
                        else
                            root.launch(e);
                    } else {
                        const e = panel.results[panel.selected];
                        if (shift)
                            panel.togglePin(e);
                        else
                            root.launch(e);
                    }
                }

            }
        }

        // --- Pinned grid (empty query) -----------------------------------

        Item {
            id: gridArea
            x: Theme.spaceMd
            y: panel.bodyTop
            width: parent.width - Theme.spaceMd * 2
            height: panel.gridHeight
            opacity: panel.gridMode ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animMedium
                }
            }

            // Hint when nothing is pinned yet.
            Text {
                visible: panel.pinnedEntries.length === 0
                width: parent.width
                height: 36
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "Right-click an app in the results to pin it"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fgVariant
            }

            Grid {
                visible: panel.pinnedEntries.length > 0
                columns: 3
                spacing: panel.tileSpacing

                Repeater {
                    model: ShellState.launcherSlots

                    delegate: Rectangle {
                        id: tile
                        required property int index
                        readonly property var entry: panel.pinnedEntries[index] || null
                        readonly property bool current: index === panel.gridIndex

                        width: (gridArea.width - panel.tileSpacing * 2) / 3
                        height: panel.tileHeight
                        radius: Theme.radiusMedium
                        // Filled tiles are tinted; empty slots are faint placeholders.
                        color: entry ? (current ? Theme.selectFill : (tileMouse.containsMouse ? Theme.hover : Qt.alpha(Theme.fg, 0.06))) : Qt.alpha(Theme.fg, 0.03)
                        border.width: entry && current ? 1 : 0
                        border.color: Theme.selectBorder

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.animFast
                            }
                        }

                        IconImage {
                            visible: tile.entry !== null
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            width: 40
                            height: 40
                            source: tile.entry ? Quickshell.iconPath(tile.entry.icon, "application-x-executable") : ""
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            enabled: tile.entry !== null
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onEntered: panel.gridIndex = tile.index
                            onClicked: m => {
                                if (m.button === Qt.RightButton)
                                    panel.togglePin(tile.entry);
                                else
                                    root.launch(tile.entry);
                            }
                        }
                    }
                }
            }
        }

        // --- Results (non-empty query) -------------------------------------

        ListView {
            id: list
            x: Theme.spaceMd
            y: panel.bodyTop
            width: parent.width - Theme.spaceMd * 2
            height: Math.max(0, parent.height - panel.bodyTop - Theme.spaceMd)
            clip: true
            spacing: 2
            model: panel.results
            opacity: panel.gridMode ? 0 : 1
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animMedium
                }
            }

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool pinned: ShellState.isPinned(modelData.id)
                readonly property bool isSelected: index === panel.selected

                width: list.width
                height: 50
                radius: Theme.radiusMedium
                color: isSelected ? Theme.selectFill : (rowMouse.containsMouse ? Theme.hover : "transparent")

                IconImage {
                    id: icon
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    source: Quickshell.iconPath(row.modelData.icon, "application-x-executable")
                }

                Column {
                    anchors.left: icon.right
                    anchors.leftMargin: Theme.spaceMd
                    anchors.right: pinGlyph.left
                    anchors.rightMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        width: parent.width
                        text: row.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontNormal
                        font.bold: true
                        color: row.isSelected ? Theme.selectText : Theme.fg
                    }

                    Text {
                        width: parent.width
                        visible: text !== ""
                        text: row.modelData.genericName || row.modelData.comment || ""
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: row.isSelected ? Theme.selectText : Theme.fgVariant
                    }
                }

                // Pin marker (Material Design "pin" glyph).
                Text {
                    id: pinGlyph
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    width: row.pinned ? implicitWidth : 0
                    visible: row.pinned
                    text: String.fromCodePoint(0xF0403)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontIcon
                    color: row.isSelected ? Theme.selectText : Theme.primary
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: panel.selected = row.index
                    onClicked: m => {
                        if (m.button === Qt.RightButton)
                            panel.togglePin(row.modelData);
                        else
                            root.launch(row.modelData);
                    }
                }
            }
        }
    }
}
