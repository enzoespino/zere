// Clipboard history (SUPER+V) on top of cliphist, with search-as-you-type and
// pinning. Enter or click: copies the entry to the clipboard (paste it with
// Ctrl+V). Tab or the pin glyph pins/unpins the selected text entry; pinned
// entries stay on top and survive cliphist wipes (clip-pins.json).
import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../theme"
import "../services"

Scope {
    id: root

    property bool open: false
    property var entries: []
    // Pinned texts: [{ text: "full text" }, ...] persisted in clip-pins.json.
    property var pins: []

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            root.setOpen(!root.open);
        }
        function show(): void {
            root.setOpen(true);
        }
        function hide(): void {
            root.setOpen(false);
        }
    }

    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
    }

    Process {
        id: copier
    }

    FileView {
        id: pinFile
        path: ShellState.stateDir + "/clip-pins.json"
        blockLoading: true
        printErrors: false
    }

    // Decodes a cliphist entry to its full text, then pins it.
    Process {
        id: decoder
        property string wanted: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const full = this.text;
                if (full.trim() !== "")
                    root.addPin(full);
            }
        }
    }

    Component.onCompleted: {
        try {
            const data = JSON.parse(pinFile.text());
            if (Array.isArray(data))
                pins = data.filter(p => p && typeof p.text === "string");
        } catch (e) {
            pins = [];
        }
    }

    function savePins() {
        pinFile.setText(JSON.stringify(pins, null, 2));
    }

    function addPin(text) {
        for (let i = 0; i < pins.length; i++) {
            if (pins[i].text === text)
                return;
        }
        pins = pins.concat([{
                    text: text
                }]);
        savePins();
    }

    function removePin(text) {
        pins = pins.filter(p => p.text !== text);
        savePins();
    }

    // Pin or unpin a result row. Images ("[[ binary data ... ]]") cannot be pinned.
    function togglePin(entry) {
        if (!entry)
            return;
        if (entry.pinned) {
            removePin(entry.text);
            return;
        }
        if (entry.text.indexOf("[[ binary data") === 0)
            return;
        decoder.command = ["cliphist", "decode", entry.id];
        decoder.running = false;
        decoder.running = true;
    }

    function setOpen(value) {
        open = value;
        if (value && !lister.running)
            lister.running = true;
    }

    // Each line of `cliphist list` is "ID<TAB>preview".
    function parse(text) {
        const out = [];
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const tab = lines[i].indexOf("\t");
            if (tab < 0)
                continue;
            out.push({
                id: lines[i].slice(0, tab),
                text: lines[i].slice(tab + 1)
            });
        }
        entries = out;
    }

    // Pinned entries first, then the cliphist history; both filtered by the query.
    function filtered(q) {
        const needle = q.trim().toLowerCase();
        const pinned = [];
        for (let i = 0; i < pins.length; i++) {
            pinned.push({
                id: "",
                text: pins[i].text.replace(/\s+/g, " "),
                full: pins[i].text,
                pinned: true
            });
        }
        const history = entries.map(e => ({
                    id: e.id,
                    text: e.text,
                    full: "",
                    pinned: false
                }));
        const all = pinned.concat(history);
        if (needle === "")
            return all.slice(0, 50);
        return all.filter(e => e.text.toLowerCase().indexOf(needle) >= 0).slice(0, 50);
    }

    function pick(entry) {
        if (!entry)
            return;
        if (entry.pinned)
            copier.command = ["wl-copy", "--", entry.full];
        else
            copier.command = ["sh", "-c", "cliphist decode \"$1\" | wl-copy", "sh", entry.id];
        copier.running = false;
        copier.running = true;
        open = false;
    }

    OverlayPanel {
        id: panel

        open: root.open
        panelWidth: 640
        panelHeight: 76 + Math.max(1, Math.min(results.length, 8)) * 44 + 12
        onDismissed: root.open = false

        property string query: ""
        property int selected: 0
        readonly property var results: root.filtered(query)

        onVisibleChanged: {
            if (visible) {
                query = "";
                selected = 0;
                field.text = "";
                field.forceActiveFocus();
            }
        }

        onSelectedChanged: list.positionViewAtIndex(selected, ListView.Contain)

        Rectangle {
            x: Theme.spaceMd
            y: Theme.spaceMd
            width: parent.width - Theme.spaceMd * 2
            height: 52
            radius: Theme.radiusMedium
            color: Theme.surfaceVariant

            TextInput {
                id: field
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLarge
                color: Theme.fg
                selectionColor: Theme.primary
                selectedTextColor: Theme.primaryText
                clip: true

                onTextChanged: {
                    panel.query = text;
                    panel.selected = 0;
                }
                Keys.onDownPressed: panel.selected = Math.min(panel.selected + 1, panel.results.length - 1)
                Keys.onUpPressed: panel.selected = Math.max(panel.selected - 1, 0)
                Keys.onReturnPressed: root.pick(panel.results[panel.selected])
                Keys.onEnterPressed: root.pick(panel.results[panel.selected])
                Keys.onTabPressed: root.togglePin(panel.results[panel.selected])

                Text {
                    visible: field.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search clipboard…"
                    font: field.font
                    color: Theme.fgVariant
                }
            }
        }

        ListView {
            id: list
            x: Theme.spaceMd
            y: 76
            width: parent.width - Theme.spaceMd * 2
            height: parent.height - 76 - Theme.spaceMd
            clip: true
            spacing: 2
            model: panel.results

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index

                width: list.width
                height: 42
                radius: Theme.radiusMedium
                color: index === panel.selected ? Theme.selectFill : (mouse.containsMouse ? Theme.hover : "transparent")

                // Pin glyph: filled look when pinned, dim otherwise; click toggles.
                Text {
                    id: pinGlyph
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.modelData.pinned || mouse.containsMouse || row.index === panel.selected
                    text: String.fromCodePoint(0xF0403)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontIcon
                    opacity: row.modelData.pinned ? 1.0 : 0.45
                    color: row.index === panel.selected ? Theme.selectText : Theme.primary

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePin(row.modelData)
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.right: pinGlyph.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Theme.spaceMd
                    anchors.rightMargin: Theme.spaceSm
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: row.modelData.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: row.index === panel.selected ? Theme.selectText : Theme.fg
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: panel.selected = row.index
                    onClicked: root.pick(row.modelData)
                }
            }

            Text {
                anchors.centerIn: parent
                visible: list.count === 0
                text: "History is empty"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fgVariant
            }
        }
    }
}
