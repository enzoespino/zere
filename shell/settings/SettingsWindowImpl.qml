// Settings app (type SettingsWindow, to avoid clashing with other "Settings" types): a floating window with a sidebar and one page per area.
// Values are saved to ~/.config/zere/settings.json (read back by this app) and
// ~/.config/zere/settings.lua (merged by the compositor config, below
// config.lua), then Hyprland is reloaded.
// Only keys the user actually changed are written, so profile defaults
// (e.g. no blur in the VM profile) keep working for everything else.
// Created on demand by SettingsWindow.qml (a Loader): every opening is a brand-new
// window, so a window closed by the compositor can never leave a dead one behind.
import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../theme"
import "../services"

FloatingWindow {
    id: root

    title: "Zere Settings"
    visible: true
    implicitWidth: 760
    implicitHeight: 560
    color: "transparent"

    readonly property string home: Quickshell.env("HOME")
    readonly property string cfgDir: home + "/.config/zere"

    // Settings changed by the user (nested object) and a revision counter that
    // makes bindings re-read them.
    property var cfg: ({})
    property int rev: 0
    property bool saved: false
    property string page: "general"
    property bool searching: false
    property string query: ""

    // Sidebar organisation (task-oriented sections, like hyprmod).
    readonly property var sections: [
        {
            title: "Shell",
            ids: ["general", "appearance", "theme", "colors", "workspaces", "shortcuts"]
        },
        {
            title: "Input and display",
            ids: ["input", "monitors", "nightlight", "power"]
        },
        {
            title: "Services",
            ids: ["dnd", "activity", "network", "weather", "calendar"]
        },
        {
            title: "System",
            ids: ["boot"]
        },
        {
            title: "",
            ids: ["about"]
        }
    ]

    // Sidebar icons (MDI glyphs): every row has one, the style is icon first.
    readonly property var pageIcons: ({
            general: Theme.icons.settings,
            appearance: Theme.icons.palette,
            theme: Theme.icons.theme,
            colors: Theme.icons.swatch,
            workspaces: Theme.icons.grid,
            input: Theme.icons.keyboard,
            monitors: Theme.icons.monitor,
            nightlight: Theme.icons.sleep,
            power: Theme.icons.lock,
            dnd: Theme.icons.bellOff,
            activity: Theme.icons.chart,
            shortcuts: Theme.icons.command,
            calendar: Theme.icons.calendar,
            network: Theme.icons.wifi,
            weather: Theme.icons.cloud,
            boot: Theme.icons.power,
            about: Theme.icons.info
        })

    // Flat sidebar model: section headers and pages, filtered by the search.
    readonly property var sidebarModel: {
        const q = query.trim().toLowerCase();
        const out = [];
        for (let i = 0; i < sections.length; i++) {
            const sec = sections[i];
            const items = [];
            for (let j = 0; j < sec.ids.length; j++) {
                const pg = pages.find(x => x.id === sec.ids[j]);
                if (pg && (q === "" || pg.label.toLowerCase().indexOf(q) >= 0))
                    items.push({
                        header: false,
                        id: pg.id,
                        label: pg.label,
                        icon: pageIcons[pg.id] || ""
                    });
            }
            if (items.length === 0)
                continue;
            if (sec.title !== "" && q === "")
                out.push({
                    header: true,
                    id: "",
                    label: sec.title
                });
            for (let k = 0; k < items.length; k++)
                out.push(items[k]);
        }
        return out;
    }

    readonly property var pages: [
        {
            id: "general",
            label: "General"
        },
        {
            id: "appearance",
            label: "Appearance"
        },
        {
            id: "workspaces",
            label: "Workspaces"
        },
        {
            id: "input",
            label: "Input"
        },
        {
            id: "monitors",
            label: "Monitors"
        },
        {
            id: "nightlight",
            label: "Night light"
        },
        {
            id: "power",
            label: "Power and lock"
        },
        {
            id: "dnd",
            label: "Do not disturb"
        },
        {
            id: "activity",
            label: "Activity"
        },
        {
            id: "shortcuts",
            label: "Shortcuts"
        },
        {
            id: "calendar",
            label: "Calendar"
        },
        {
            id: "network",
            label: "Network"
        },
        {
            id: "weather",
            label: "Weather"
        },
        {
            id: "theme",
            label: "Theme"
        },
        {
            id: "colors",
            label: "Colors"
        },
        {
            id: "boot",
            label: "Boot"
        },
        {
            id: "about",
            label: "About"
        }
    ]

    readonly property var appKeys: [
        {
            key: "terminal",
            label: "Terminal",
            ph: "ghostty"
        },
        {
            key: "browser",
            label: "Browser",
            ph: "zen-browser"
        },
        {
            key: "file_manager",
            label: "File manager",
            ph: "dolphin"
        },
        {
            key: "passwords",
            label: "Passwords",
            ph: "bitwarden-desktop"
        },
        {
            key: "games",
            label: "Games",
            ph: "steam"
        },
        {
            key: "music",
            label: "Music",
            ph: "spotify"
        },
        {
            key: "code",
            label: "Code editor (SUPER+C)",
            ph: "code"
        },
        {
            key: "ai",
            label: "AI command (SUPER+A)",
            ph: "gemini"
        }
    ]

    // --- Settings access ---------------------------------------------------

    function get(path, fallback) {
        const _r = rev;
        let node = cfg;
        const parts = path.split(".");
        for (let i = 0; i < parts.length; i++) {
            if (node === undefined || node === null || typeof node !== "object")
                return fallback;
            node = node[parts[i]];
        }
        return (node === undefined || node === null) ? fallback : node;
    }

    function set(path, value) {
        let node = cfg;
        const parts = path.split(".");
        for (let i = 0; i < parts.length - 1; i++) {
            if (typeof node[parts[i]] !== "object" || node[parts[i]] === null)
                node[parts[i]] = {};
            node = node[parts[i]];
        }
        node[parts[parts.length - 1]] = value;
        rev++;
        saveTimer.restart();
        if (path.indexOf("nightlight.") === 0)
            nightTimer.restart();
        if (path.indexOf("idle.") === 0)
            idleTimer.restart();
    }

    // Lock / screen-off settings take effect right away (after they are saved): hypridle is restarted.
    Timer {
        id: idleTimer
        interval: 1300
        onTriggered: ShellState.idleApplySettings()
    }

    // Night light settings take effect right away (after they are saved).
    Timer {
        id: nightTimer
        interval: 1300
        onTriggered: ShellState.nightApplySettings()
    }

    // Per-monitor entries: cfg.monitors = [{output, mode, position, scale}]
    function monitorValue(name, key, fallback) {
        const _r = rev;
        const list = Array.isArray(cfg.monitors) ? cfg.monitors : [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].output === name && list[i][key] !== undefined && list[i][key] !== "")
                return String(list[i][key]);
        }
        return fallback;
    }

    function setMonitor(name, key, value) {
        const list = Array.isArray(cfg.monitors) ? cfg.monitors : [];
        let entry = null;
        for (let i = 0; i < list.length; i++) {
            if (list[i].output === name)
                entry = list[i];
        }
        if (!entry) {
            entry = {
                output: name
            };
            list.push(entry);
        }
        entry[key] = (key === "scale" && value !== "" && !isNaN(parseFloat(value))) ? parseFloat(value) : value;
        cfg.monitors = list;
        rev++;
        saveTimer.restart();
    }

    // --- JS object -> Lua table text ---------------------------------------

    function luaStr(s) {
        return "\"" + String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\n/g, "\\n").replace(/\r/g, "\\r") + "\"";
    }

    function luaKey(k) {
        return /^[A-Za-z_][A-Za-z0-9_]*$/.test(k) ? k : "[" + luaStr(k) + "]";
    }

    function toLua(v, depth) {
        const pad = "  ".repeat(depth + 1);
        const end = "  ".repeat(depth);
        if (typeof v === "string")
            return luaStr(v);
        if (typeof v === "number" || typeof v === "boolean")
            return String(v);
        if (Array.isArray(v)) {
            if (v.length === 0)
                return "{}";
            return "{\n" + v.map(x => pad + toLua(x, depth + 1) + ",").join("\n") + "\n" + end + "}";
        }
        if (v !== null && typeof v === "object") {
            const lines = [];
            for (const k in v) {
                const val = v[k];
                if (val === undefined || val === null || val === "")
                    continue;
                const t = toLua(val, depth + 1);
                // An empty section is left out so it can never blank the defaults.
                if (t === "{}" && !Array.isArray(val))
                    continue;
                lines.push(pad + luaKey(k) + " = " + t + ",");
            }
            if (lines.length === 0)
                return "{}";
            return "{\n" + lines.join("\n") + "\n" + end + "}";
        }
        return "nil";
    }

    function luaText() {
        return "-- Generated by the Zere settings app (SUPER+COMMA). Manual overrides go in\n" + "-- config.lua, which is merged after this file and wins.\n" + "return " + toLua(cfg, 0) + "\n";
    }

    // --- Persistence ---------------------------------------------------------

    FileView {
        id: jsonFile
        path: root.cfgDir + "/settings.json"
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: luaFile
        path: root.cfgDir + "/settings.lua"
        printErrors: false
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.cfgDir]
    }

    Process {
        id: reloader
        command: ["hyprctl", "reload"]
    }

    Timer {
        id: saveTimer
        interval: 700
        onTriggered: root.save()
    }

    Timer {
        id: savedTimer
        interval: 2200
        onTriggered: root.saved = false
    }

    function save() {
        mkdir.running = true;
        jsonFile.setText(JSON.stringify(cfg, null, 2));
        luaFile.setText(luaText());
        reloader.running = false;
        reloader.running = true;
        saved = true;
        savedTimer.restart();
    }

    function load() {
        try {
            const d = JSON.parse(jsonFile.text());
            if (d && typeof d === "object")
                cfg = d;
        } catch (e) {
            cfg = {};
        }
        rev++;
    }

    Component.onCompleted: load()

    // --- Monitors (hyprctl) --------------------------------------------------

    property var monitors: []
    property string selMon: ""

    // Place `name` next to `other`: side = right | left | above | below.
    function placeMonitor(name, other, side) {
        let a = null, b = null;
        for (let i = 0; i < monitors.length; i++) {
            if (monitors[i].name === name)
                a = monitors[i];
            if (monitors[i].name === other)
                b = monitors[i];
        }
        if (!a || !b)
            return;
        let x = b.x, y = b.y;
        if (side === "right")
            x = b.x + b.lw;
        else if (side === "left")
            x = b.x - a.lw;
        else if (side === "above")
            y = b.y - a.lh;
        else
            y = b.y + b.lh;
        setMonitor(name, "position", x + "x" + y);
        // Pin the other monitor too, so "auto" placement cannot move it.
        setMonitor(other, "position", b.x + "x" + b.y);
    }

    Process {
        id: monProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(text);
                    root.monitors = arr.map(m => ({
                                name: m.name,
                                mode: m.width + "x" + m.height + "@" + Math.round(m.refreshRate),
                                pos: m.x + "x" + m.y,
                                scale: String(m.scale),
                                x: m.x,
                                y: m.y,
                                lw: Math.round(m.width / m.scale),
                                lh: Math.round(m.height / m.scale),
                                desc: (m.make || "") + " " + (m.model || ""),
                                modes: (function (list) {
                                    const seen = {}, out = [];
                                    for (let i = 0; i < (list || []).length; i++) {
                                        const mm = /^(\d+x\d+)@([\d.]+)/.exec(list[i]);
                                        if (!mm)
                                            continue;
                                        const k = mm[1] + "@" + Math.round(parseFloat(mm[2]));
                                        if (!seen[k]) {
                                            seen[k] = 1;
                                            out.push(k);
                                        }
                                    }
                                    return out;
                                })(m.availableModes)
                            }));
                    if (root.selMon === "" && root.monitors.length > 0)
                        root.selMon = root.monitors[0].name;
                } catch (e) {
                    root.monitors = [];
                }
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            load();
            monProc.running = false;
            monProc.running = true;
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (root.searching) {
                root.searching = false;
                root.query = "";
            } else {
                root.visible = false;
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+F"
        onActivated: {
            root.searching = true;
            searchInput.forceActiveFocus();
        }
    }

    // --- UI --------------------------------------------------------------------

    // Square and borderless on purpose: Hyprland rounds the window and draws the
    // colored border, so the border hugs the content with no gap.
    GlassSurface {
        anchors.fill: parent
        radius: 0
        shadow: false
        border.width: 0
        clip: true

        // Sidebar
        Rectangle {
            id: sidebar
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 200
            color: Qt.alpha(Theme.fg, 0.05)

            Column {
                id: sideCol
                anchors.fill: parent
                anchors.margins: Theme.spaceMd
                spacing: 2

                // Title row with the search toggle.
                Item {
                    width: parent.width
                    height: 36

                    Image {
                        id: sideMark
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spaceSm
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 15
                        source: Qt.resolvedUrl("../assets/brand/mark-" + (Theme.isLight ? "black" : "white") + ".svg")
                        sourceSize.width: 112
                        sourceSize.height: 58
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }

                    Text {
                        anchors.left: sideMark.right
                        anchors.leftMargin: Theme.spaceSm
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Zere"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fontLarge
                        font.bold: true
                        color: Theme.fg
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spaceSm
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.icons.search
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontIcon
                        color: root.searching ? Theme.primary : Theme.fgVariant

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.searching = !root.searching;
                                if (root.searching)
                                    searchInput.forceActiveFocus();
                                else
                                    root.query = "";
                            }
                        }
                    }
                }

                // Search field (Ctrl+F). Enter jumps to the first match.
                Rectangle {
                    visible: root.searching
                    width: parent.width
                    height: 32
                    radius: Theme.radiusSmall
                    color: Qt.alpha(Theme.fg, 0.08)
                    border.width: searchInput.activeFocus ? 1 : 0
                    border.color: Theme.primary

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceMd
                        anchors.rightMargin: Theme.spaceMd
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontNormal
                        color: Theme.fg
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.primaryText
                        onTextChanged: root.query = text
                        onAccepted: {
                            const first = root.sidebarModel.find(x => !x.header);
                            if (first)
                                root.page = first.id;
                        }
                    }
                }

                Repeater {
                    model: root.sidebarModel

                    delegate: Item {
                        id: entry
                        required property var modelData

                        width: parent.width
                        height: modelData.header ? 30 : 36

                        // Section header.
                        Text {
                            visible: entry.modelData.header
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.spaceSm
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 4
                            text: entry.modelData.label.toUpperCase()
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1
                            color: Theme.fgVariant
                        }

                        // Page row.
                        Rectangle {
                            visible: !entry.modelData.header
                            anchors.fill: parent
                            radius: Theme.radiusMedium
                            color: root.page === entry.modelData.id ? Theme.selectFill : (tabArea.containsMouse ? Qt.alpha(Theme.fg, 0.08) : "transparent")

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.animFast
                                }
                            }

                            Text {
                                id: rowIcon
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.spaceMd
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: entry.modelData.icon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontIcon
                                color: root.page === entry.modelData.id ? Theme.selectText : Theme.fgVariant
                            }

                            Text {
                                anchors.left: rowIcon.right
                                anchors.leftMargin: Theme.spaceSm
                                anchors.verticalCenter: parent.verticalCenter
                                text: entry.modelData.label
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontNormal
                                font.bold: root.page === entry.modelData.id
                                color: root.page === entry.modelData.id ? Theme.selectText : Theme.fg
                            }

                            MouseArea {
                                id: tabArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.page = entry.modelData.id
                            }
                        }
                    }
                }
            }
        }

        // Page area
        Flickable {
            id: flick
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: footer.top
            anchors.margins: Theme.spaceLg
            contentWidth: width
            contentHeight: pageLoader.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Loader {
                id: pageLoader
                width: flick.width
                height: item ? item.implicitHeight : 0
                sourceComponent: {
                    switch (root.page) {
                    case "appearance":
                        return pageAppearance;
                    case "workspaces":
                        return pageWorkspaces;
                    case "input":
                        return pageInput;
                    case "monitors":
                        return pageMonitors;
                    case "nightlight":
                        return pageNightLight;
                    case "power":
                        return pagePower;
                    case "dnd":
                        return pageDnd;
                    case "shortcuts":
                        return pageShortcuts;
                    case "calendar":
                        return pageCalendar;
                    case "activity":
                        return pageActivity;
                    case "colors":
                        return pageColors;
                    case "network":
                        return pageNetwork;
                    case "weather":
                        return pageWeather;
                    case "theme":
                        return pageTheme;
                    case "boot":
                        return pageBoot;
                    case "about":
                        return pageAbout;
                    default:
                        return pageGeneral;
                    }
                }
            }
        }

        // Footer: save status
        Item {
            id: footer
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 36

            // Only confirms a save; no permanent hint text.
            Text {
                anchors.right: parent.right
                anchors.rightMargin: Theme.spaceLg
                anchors.verticalCenter: parent.verticalCenter
                visible: root.saved
                text: "Saved"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.primary
            }
        }
    }

    // --- Pages -------------------------------------------------------------------

    Component {
        id: pageGeneral

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "General"
            }

            // Profile picture (login screen). Type the path of an image.
            SettingsField {
                width: parent.width
                label: "Profile picture"
                hint: "Path of an image, e.g. ~/Pictures/me.png (login screen)"
                placeholder: "~/Pictures/me.png"
                onCommitted: v => ShellState.setAvatar(v)
            }

            Chip {
                label: "Remove profile picture"
                onClicked: ShellState.setAvatar("")
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Programs launched by the app shortcuts. Leave a field empty to use the default."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            Repeater {
                model: root.appKeys

                delegate: SettingsField {
                    required property var modelData

                    width: parent.width
                    label: modelData.label
                    placeholder: modelData.ph
                    text: root.get("apps." + modelData.key, "")
                    onCommitted: value => root.set("apps." + modelData.key, value.trim())
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Launcher grid"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [3, 6, 9]
                    Chip {
                        required property int modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData + " apps"
                        active: ShellState.launcherSlots === modelData
                        onClicked: ShellState.setLauncherSlots(modelData)
                    }
                }
            }
        }
    }

    Component {
        id: pageAppearance

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Appearance"
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Bar style"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [["transparent", "Transparent"], ["notch", "Notch"]]
                    Chip {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData[1]
                        active: ShellState.barStyle === modelData[0]
                        onClicked: ShellState.setBarStyle(modelData[0])
                    }
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Weather in the bar"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: ShellState.showWeather ? "Shown" : "Hidden"
                    active: ShellState.showWeather
                    onClicked: ShellState.setShowWeather(!ShellState.showWeather)
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Media in the bar"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: ShellState.showMedia ? "Shown" : "Hidden"
                    active: ShellState.showMedia
                    onClicked: ShellState.setShowMedia(!ShellState.showMedia)
                }
            }

            SettingsToggle {
                label: "Activity in the bar"
                checked: ShellState.showActivity
                textOn: "Shown"
                textOff: "Hidden"
                onToggled: v => ShellState.setPref("showActivity", v)
            }

            SettingsToggle {
                label: "VPN indicator"
                checked: ShellState.showVpn
                textOn: "Shown"
                textOff: "Hidden"
                onToggled: v => ShellState.setPref("showVpn", v)
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Bar text color"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [["auto", "Automatic"], ["light", "White"], ["dark", "Black"]]
                    Chip {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData[1]
                        active: ShellState.barTextMode === modelData[0]
                        onClicked: ShellState.setBarTextMode(modelData[0])
                    }
                }
            }

            SettingsToggle {
                label: "Tailscale"
                checked: ShellState.showTailscale
                onToggled: v => ShellState.setPref("showTailscale", v)
            }

            SettingsToggle {
                label: "Bitwarden"
                checked: ShellState.showBitwarden
                onToggled: v => ShellState.setPref("showBitwarden", v)
            }

            Row {
                visible: ShellState.showBitwarden
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Bitwarden server"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Chip {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Official app"
                    active: ShellState.bitwardenMode === "official"
                    onClicked: ShellState.setBitwarden("official", ShellState.bitwardenUrl)
                }
                Chip {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "My own server"
                    active: ShellState.bitwardenMode === "selfhosted"
                    onClicked: ShellState.setBitwarden("selfhosted", ShellState.bitwardenUrl)
                }
            }

            SettingsField {
                visible: ShellState.showBitwarden && ShellState.bitwardenMode === "selfhosted"
                width: parent.width
                label: "Server address"
                hint: "Your Vaultwarden (or Bitwarden) web vault, e.g. https://vault.example.com"
                placeholder: "https://vault.example.com"
                text: ShellState.bitwardenUrl
                onCommitted: v => ShellState.setBitwarden("selfhosted", v.trim())
            }

            SettingsSlider {
                width: parent.width
                label: "Inner gaps"
                from: 0
                to: 30
                value: root.get("appearance.gaps_in", 5)
                onChanged: v => root.set("appearance.gaps_in", v)
            }

            SettingsSlider {
                width: parent.width
                label: "Outer gaps"
                from: 0
                to: 60
                value: root.get("appearance.gaps_out", 12)
                onChanged: v => root.set("appearance.gaps_out", v)
            }

            SettingsSlider {
                width: parent.width
                label: "Corner rounding"
                from: 0
                to: 30
                value: root.get("appearance.rounding", 16)
                onChanged: v => root.set("appearance.rounding", v)
            }

            SettingsSlider {
                width: parent.width
                label: "Border size"
                from: 0
                to: 6
                value: root.get("appearance.border_size", 2)
                onChanged: v => root.set("appearance.border_size", v)
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Blur"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: root.get("appearance.blur.enabled", true) ? "On" : "Off"
                    active: root.get("appearance.blur.enabled", true)
                    onClicked: root.set("appearance.blur.enabled", !root.get("appearance.blur.enabled", true))
                }
            }
        }
    }

    Component {
        id: pageWorkspaces

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Workspaces"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "When a workspace already has this many tiled windows, the next one opens on the next workspace with room. 0 disables the limit."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            SettingsSlider {
                width: parent.width
                label: "Windows per workspace"
                from: 0
                to: 8
                value: root.get("max_windows_per_workspace", 4)
                onChanged: v => root.set("max_windows_per_workspace", v)
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Follow the moved window"
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: root.get("limit_follow", true) ? "On" : "Off"
                    active: root.get("limit_follow", true)
                    onClicked: root.set("limit_follow", !root.get("limit_follow", true))
                }
            }
        }
    }

    Component {
        id: pageInput

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Input"
            }

            SettingsField {
                width: parent.width
                label: "Keyboard layout"
                placeholder: "es"
                text: root.get("input.kb_layout", "")
                onCommitted: value => root.set("input.kb_layout", value.trim())
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "XKB layout code, e.g. es, us, de. Several layouts: us,es."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageMonitors

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceMd

            SettingsTitle {
                text: "Monitors"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.monitors.length === 0 ? "No monitors reported by Hyprland." : "Mode as WIDTHxHEIGHT@RATE, position as XxY, scale as a number. Empty = automatic."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            // Primary monitor: where the bar is shown (applied at next login).
            Text {
                visible: root.monitors.length > 0
                text: "Primary monitor"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                font.bold: true
                color: Theme.fg
            }

            Row {
                visible: root.monitors.length > 0
                spacing: Theme.spaceSm

                Repeater {
                    model: root.monitors

                    delegate: Chip {
                        required property var modelData

                        label: modelData.name
                        active: root.get("primary_monitor", "") === modelData.name || (root.get("primary_monitor", "") === "" && modelData === root.monitors[0])
                        onClicked: root.set("primary_monitor", modelData.name)
                    }
                }
            }

            Text {
                visible: root.monitors.length > 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: "The top bar appears only on this monitor. Takes effect after reloading (done automatically) / next login for the bar monitor."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            // Layout map: click a monitor to edit it.
            Rectangle {
                visible: root.monitors.length > 0
                width: parent.width
                height: 170
                radius: Theme.radiusMedium
                color: Theme.surfaceVariant
                clip: true

                readonly property real minX: Math.min.apply(null, root.monitors.map(m => m.x).concat([0]))
                readonly property real minY: Math.min.apply(null, root.monitors.map(m => m.y).concat([0]))
                readonly property real maxX: Math.max.apply(null, root.monitors.map(m => m.x + m.lw).concat([1]))
                readonly property real maxY: Math.max.apply(null, root.monitors.map(m => m.y + m.lh).concat([1]))
                readonly property real k: Math.min((width - 40) / Math.max(1, maxX - minX), (height - 40) / Math.max(1, maxY - minY))

                Repeater {
                    model: root.monitors

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool sel: root.selMon === modelData.name
                        x: 20 + (parent.width - 40 - (parent.maxX - parent.minX) * parent.k) / 2 + (modelData.x - parent.minX) * parent.k
                        y: 20 + (parent.height - 40 - (parent.maxY - parent.minY) * parent.k) / 2 + (modelData.y - parent.minY) * parent.k
                        width: modelData.lw * parent.k - 4
                        height: modelData.lh * parent.k - 4
                        radius: 6
                        color: sel ? Theme.selectFill : Theme.surface
                        border.width: 2
                        border.color: sel ? Theme.selectBorder : Theme.outline

                        Column {
                            anchors.centerIn: parent
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.name + (root.get("primary_monitor", "") === modelData.name ? " ★" : "")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontNormal
                                font.bold: true
                                color: sel ? Theme.selectText : Theme.fg
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.mode
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSmall
                                color: sel ? Theme.selectText : Theme.fgVariant
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selMon = modelData.name
                        }
                    }
                }
            }

            Repeater {
                model: root.monitors.filter(m => m.name === root.selMon)

                delegate: Column {
                    id: mon
                    required property var modelData

                    width: parent.width
                    spacing: Theme.spaceSm

                    Text {
                        text: mon.modelData.name + (mon.modelData.desc.trim() !== "" ? "  ·  " + mon.modelData.desc.trim() : "")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontNormal
                        font.bold: true
                        color: Theme.fg
                    }

                    Text {
                        text: "Resolution and refresh rate"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fgVariant
                    }
                    Flow {
                        width: parent.width
                        spacing: Theme.spaceXs
                        Chip {
                            label: "Auto"
                            active: root.monitorValue(mon.modelData.name, "mode", "") === ""
                            onClicked: root.setMonitor(mon.modelData.name, "mode", "")
                        }
                        Repeater {
                            model: mon.modelData.modes.slice(0, 12)
                            Chip {
                                required property string modelData
                                label: modelData
                                active: root.monitorValue(mon.modelData.name, "mode", "") === modelData
                                onClicked: root.setMonitor(mon.modelData.name, "mode", modelData)
                            }
                        }
                    }

                    Text {
                        text: "Scale"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fgVariant
                    }
                    Row {
                        spacing: Theme.spaceXs
                        Repeater {
                            model: ["1", "1.25", "1.5", "1.75", "2"]
                            Chip {
                                required property string modelData
                                label: modelData
                                active: parseFloat(root.monitorValue(mon.modelData.name, "scale", mon.modelData.scale)) === parseFloat(modelData)
                                onClicked: root.setMonitor(mon.modelData.name, "scale", modelData)
                            }
                        }
                    }

                    Text {
                        visible: root.monitors.length > 1
                        text: "Place it relative to another monitor"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fgVariant
                    }
                    Flow {
                        visible: root.monitors.length > 1
                        width: parent.width
                        spacing: Theme.spaceXs
                        Repeater {
                            model: {
                                const out = [];
                                const sides = ["right", "left", "above", "below"];
                                for (let i = 0; i < root.monitors.length; i++) {
                                    if (root.monitors[i].name === mon.modelData.name)
                                        continue;
                                    for (let j = 0; j < sides.length; j++)
                                        out.push({
                                            other: root.monitors[i].name,
                                            side: sides[j]
                                        });
                                }
                                return out;
                            }
                            Chip {
                                required property var modelData
                                label: modelData.side + " of " + modelData.other
                                onClicked: root.placeMonitor(mon.modelData.name, modelData.other, modelData.side)
                            }
                        }
                    }

                    Row {
                        spacing: Theme.spaceXs
                        Chip {
                            label: "Bar on this monitor"
                            active: root.get("primary_monitor", "") === mon.modelData.name
                            onClicked: root.set("primary_monitor", mon.modelData.name)
                        }
                        Chip {
                            label: "Reset this monitor"
                            onClicked: {
                                const l = (root.cfg.monitors || []).filter(e => e.output !== mon.modelData.name);
                                root.cfg.monitors = l;
                                root.rev++;
                                saveTimer.restart();
                            }
                        }
                    }

                    SettingsField {
                        width: parent.width
                        label: "Position (advanced)"
                        placeholder: mon.modelData.pos
                        text: root.monitorValue(mon.modelData.name, "position", "")
                        onCommitted: value => root.setMonitor(mon.modelData.name, "position", value.trim())
                    }
                }
            }
        }
    }

    Component {
        id: pagePower

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Power and lock"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "What happens when you stop using the computer. The keep-awake button (the coffee cup in the bar) turns all of this off while it is on. Changes apply immediately."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            SettingsToggle {
                label: "Lock when idle"
                checked: root.get("idle.lock_enabled", true)
                onToggled: v => root.set("idle.lock_enabled", v)
            }

            SettingsSlider {
                width: parent.width
                visible: root.get("idle.lock_enabled", true)
                label: "Lock after (minutes)"
                from: 1
                to: 60
                value: root.get("idle.lock_minutes", 5)
                onChanged: v => root.set("idle.lock_minutes", v)
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: root.get("idle.lock_enabled", true) ? "Once locked" : "When idle"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: "Turn screen off"
                    active: root.get("idle.off_enabled", true)
                    onClicked: root.set("idle.off_enabled", true)
                }

                Chip {
                    label: root.get("idle.lock_enabled", true) ? "Keep lock screen on" : "Keep screen on"
                    active: !root.get("idle.off_enabled", true)
                    onClicked: root.set("idle.off_enabled", false)
                }
            }

            SettingsSlider {
                width: parent.width
                visible: root.get("idle.off_enabled", true)
                label: root.get("idle.lock_enabled", true) ? "Screen off after locking (minutes)" : "Screen off after (minutes)"
                from: 1
                to: 60
                value: root.get("idle.off_minutes", 5)
                onChanged: v => root.set("idle.off_minutes", v)
            }

            SettingsToggle {
                visible: ShellState.isLaptop
                label: "Suspend (laptop)"
                checked: root.get("idle.suspend", true)
                onToggled: v => root.set("idle.suspend", v)
            }

            SettingsSlider {
                width: parent.width
                visible: ShellState.isLaptop && root.get("idle.suspend", true)
                label: "Suspend after screen off (minutes)"
                from: 1
                to: 60
                value: root.get("idle.suspend_minutes", 5)
                onChanged: v => root.set("idle.suspend_minutes", v)
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.get("idle.lock_enabled", true) ? "Total time before the screen turns off: " + (root.get("idle.lock_minutes", 5) + root.get("idle.off_minutes", 5)) + " minutes of inactivity." : ""
                visible: root.get("idle.lock_enabled", true) && root.get("idle.off_enabled", true)
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageNightLight

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Night light"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Warmer screen colors in the evening. Changes apply immediately."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Enabled"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: root.get("nightlight.enabled", false) ? "On" : "Off"
                    active: root.get("nightlight.enabled", false)
                    onClicked: root.set("nightlight.enabled", !root.get("nightlight.enabled", false))
                }
            }

            SettingsSlider {
                width: parent.width
                label: "Temperature (K)"
                from: 2500
                to: 6500
                value: root.get("nightlight.temperature", 4500)
                onChanged: v => root.set("nightlight.temperature", v)
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Automatic schedule"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: root.get("nightlight.auto", true) ? "On" : "Off"
                    active: root.get("nightlight.auto", true)
                    onClicked: root.set("nightlight.auto", !root.get("nightlight.auto", true))
                }
            }

            SettingsField {
                width: parent.width
                label: "Start (HH:MM)"
                placeholder: "20:00"
                text: root.get("nightlight.start", "")
                onCommitted: value => root.set("nightlight.start", value.trim())
            }

            SettingsField {
                width: parent.width
                label: "Stop (HH:MM)"
                placeholder: "07:00"
                text: root.get("nightlight.stop", "")
                onCommitted: value => root.set("nightlight.stop", value.trim())
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "With the schedule off, night light stays on whenever it is enabled. Empty times use 20:00 to 07:00."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageShortcuts

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceXs

            SettingsTitle {
                text: "Shortcuts"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "SUPER is the Windows key. Programs are changed in General."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            Repeater {
                model: [
                    {h: "Applications"},
                    {k: "SUPER + Enter", d: "Terminal"},
                    {k: "SUPER + Space", d: "Launcher"},
                    {k: "SUPER + W", d: "Browser"},
                    {k: "SUPER + E", d: "Files"},
                    {k: "SUPER + B", d: "Passwords"},
                    {k: "SUPER + G", d: "Games"},
                    {k: "SUPER + S", d: "Music"},
                    {k: "SUPER + C", d: "Code editor"},
                    {k: "SUPER + A", d: "AI (terminal with the AI command)"},
                    {h: "Windows"},
                    {k: "SUPER + Q", d: "Close window"},
                    {k: "SUPER + F", d: "Window alone (bar stays)"},
                    {k: "SUPER + SHIFT + F", d: "Real fullscreen (games)"},
                    {k: "SUPER + arrows", d: "Move focus"},
                    {k: "SUPER + 1..0", d: "Go to workspace"},
                    {k: "SUPER + SHIFT + 1..0", d: "Send window to workspace"},
                    {k: "SUPER + scroll", d: "Next / previous workspace"},
                    {k: "SUPER + drag (left / right)", d: "Move / resize window"},
                    {h: "Shell"},
                    {k: "SUPER + V", d: "Clipboard history"},
                    {k: "SUPER + SHIFT + W", d: "Wallpaper picker"},
                    {k: "SUPER + ,", d: "Settings"},
                    {h: "Session"},
                    {k: "SUPER + L", d: "Lock screen"},
                    {k: "SUPER + Esc", d: "Session menu"},
                    {k: "SUPER + SHIFT + M", d: "Log out now"},
                    {h: "Capture"},
                    {k: "Print", d: "Region to clipboard"},
                    {k: "SHIFT + Print", d: "Full screen to file"},
                    {k: "SUPER + SHIFT + C", d: "Color picker"},
                    {k: "SUPER + SHIFT + R", d: "Record a region (again to stop)"},
                    {k: "SUPER + CTRL + R", d: "Record the screen (again to stop)"}
                ]

                delegate: Item {
                    required property var modelData
                    width: parent.width
                    height: modelData.h ? 36 : 26

                    Text {
                        visible: !!modelData.h
                        anchors.bottom: parent.bottom
                        text: modelData.h || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        font.bold: true
                        color: Theme.fgVariant
                    }
                    Text {
                        visible: !modelData.h
                        anchors.verticalCenter: parent.verticalCenter
                        width: 230
                        text: modelData.k || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontNormal
                        color: Theme.fg
                    }
                    Text {
                        visible: !modelData.h
                        anchors.verticalCenter: parent.verticalCenter
                        x: 240
                        text: modelData.d || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontNormal
                        color: Theme.fgVariant
                    }
                }
            }
        }
    }

    Component {
        id: pageCalendar

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Calendar"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Add the private iCal (.ics) links of your calendars to see their events in the clock's calendar. Google Calendar: Settings > your calendar > \"Secret address in iCal format\". Outlook, iCloud, Nextcloud and Proton also give .ics links. Only https links are accepted. Separate several links with spaces. Zere only reads them (refreshed every 15 minutes); recurring events with simple rules are supported."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            SettingsField {
                width: parent.width
                label: "Calendar links"
                placeholder: "https://.../basic.ics"
                text: ShellState.calendarFeeds.join(" ")
                onCommitted: v => ShellState.setCalendarFeeds(v)
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: ShellState.calendarFeeds.length + " link(s) saved. Treat them like passwords: anyone with the link can read your calendar."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageActivity

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Activity"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "The chip icon in the bar opens a small performance panel (CPU, memory, GPU, temperatures, network, disk). Zere warns you with a notification and a sound when something gets too hot."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            SettingsToggle {
                label: "Activity in the bar"
                checked: ShellState.showActivity
                textOn: "Shown"
                textOff: "Hidden"
                onToggled: v => ShellState.setPref("showActivity", v)
            }

            SettingsToggle {
                label: "Sound alerts"
                checked: ShellState.tempSound
                onToggled: v => ShellState.setPref("tempSound", v)
            }

            Row {
                spacing: Theme.spaceMd
                height: 44
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Warning at"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [70, 75, 80, 85]
                    Chip {
                        required property int modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData + "°"
                        active: ShellState.tempWarn === modelData
                        onClicked: ShellState.setPref("tempWarn", modelData)
                    }
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Critical at"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [85, 90, 95]
                    Chip {
                        required property int modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData + "°"
                        active: ShellState.tempCrit === modelData
                        onClicked: ShellState.setPref("tempCrit", modelData)
                    }
                }
            }

            Row {
                spacing: Theme.spaceSm
                Chip {
                    label: "Test sound"
                    onClicked: SystemStats.testSound()
                }
                Chip {
                    label: SystemStats.snoozed ? "Snoozed (click to resume)" : "Snooze 1 h"
                    active: SystemStats.snoozed
                    onClicked: SystemStats.snoozeUntil = SystemStats.snoozed ? 0 : Date.now() + 3600000
                }
            }
        }
    }

    Component {
        id: pageColors

        Column {
            id: colorsPage
            width: parent ? parent.width : 0
            spacing: Theme.spaceMd

            readonly property var swatches: ["#6750a4", "#d0bcff", "#2e7d32", "#00897b", "#0288d1", "#1565c0", "#c62828", "#ef6c00", "#f9a825", "#ad1457", "#8d6e63", "#607d8b"]

            SettingsTitle {
                text: "Colors"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "By default the accent follows your wallpaper. Pick a color to use it instead (it is always darkened a bit). It applies to panels, window borders, Dolphin folders, Ghostty and more."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            Chip {
                label: "Follow the wallpaper"
                active: ShellState.accent === ""
                onClicked: ShellState.setAccent("")
            }

            Flow {
                width: parent.width
                spacing: Theme.spaceSm

                Repeater {
                    model: colorsPage.swatches

                    Rectangle {
                        required property string modelData
                        width: 40
                        height: 40
                        radius: 20
                        color: modelData
                        border.width: ShellState.accent.toLowerCase() === modelData ? 3 : 1
                        border.color: ShellState.accent.toLowerCase() === modelData ? Theme.fg : Theme.outline

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.setAccent(parent.modelData)
                        }
                    }
                }
            }

            SettingsField {
                width: parent.width
                label: "Custom (#rrggbb)"
                placeholder: "#6750a4"
                text: ShellState.accent
                onCommitted: value => {
                    let v = value.trim().toLowerCase();
                    if (v !== "" && v[0] !== "#")
                        v = "#" + v;
                    if (v === "" || /^#[0-9a-f]{6}$/.test(v))
                        ShellState.setAccent(v);
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Light or dark mode is still chosen in Theme."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageDnd

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Do not disturb"
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Schedule"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Chip {
                    label: root.get("dnd_schedule.enabled", false) ? "On" : "Off"
                    active: root.get("dnd_schedule.enabled", false)
                    onClicked: root.set("dnd_schedule.enabled", !root.get("dnd_schedule.enabled", false))
                }
            }

            SettingsField {
                width: parent.width
                label: "Start (HH:MM)"
                placeholder: "22:00"
                text: root.get("dnd_schedule.start", "")
                onCommitted: value => root.set("dnd_schedule.start", value.trim())
            }

            SettingsField {
                width: parent.width
                label: "Stop (HH:MM)"
                placeholder: "07:00"
                text: root.get("dnd_schedule.stop", "")
                onCommitted: value => root.set("dnd_schedule.stop", value.trim())
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Notifications are silenced between the two times. A manual toggle in the bar is respected until the next start or stop time."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageNetwork

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceMd

            SettingsTitle {
                text: "Network"
            }

            Row {
                spacing: Theme.spaceSm

                Chip {
                    label: "VPN and connections"
                    onClicked: Quickshell.execDetached(["nm-connection-editor"])
                }
                Chip {
                    label: "Printers"
                    onClicked: Quickshell.execDetached(["system-config-printer"])
                }
            }

            // Loaded separately: a failure here does not break the other pages.
            Loader {
                width: parent.width
                height: item ? item.implicitHeight : 0
                source: "../control/NetworkSection.qml"
            }

            Loader {
                width: parent.width
                height: item ? item.implicitHeight : 0
                source: "../control/BluetoothSection.qml"
            }
        }
    }

    // Runs a command in a terminal window that stays open until Enter (the boot commands need sudo, so they
    // ask for the password there).
    function runInTerminal(args) {
        Quickshell.execDetached(["sh", "-c", 'for t in ghostty kitty alacritty foot xterm; do command -v "$t" >/dev/null 2>&1 && exec "$t" -e sh -c \'"$@"; echo; printf "Done. Press Enter to close. "; read -r _\' sh "$@"; done', "sh"].concat(args));
    }

    Component {
        id: pageBoot

        Column {
            id: bootCol
            width: parent ? parent.width : 0
            spacing: Theme.spaceMd

            property bool splashOn: false
            property string hold: ""
            property bool retain: false

            Process {
                id: bootProbe
                command: ["sh", "-c", 'grep -qs "^Theme=zere" /etc/plymouth/plymouthd.conf && grep -qw splash /proc/cmdline && echo on || echo off; grep -os "zere-splash-hold [0-9]*" /etc/systemd/system/plymouth-quit.service.d/zere-hold.conf | cut -d" " -f2; test -f /etc/systemd/system/plymouth-quit.service.d/zere-retain.conf && echo retain']
                running: true
                stdout: StdioCollector {
                    onStreamFinished: {
                        const lines = text.split("\n");
                        bootCol.splashOn = lines[0].trim() === "on";
                        bootCol.hold = (lines[1] || "").trim() === "retain" ? "" : (lines[1] || "").trim();
                        bootCol.retain = lines.indexOf("retain") >= 0;
                    }
                }
            }

            SettingsTitle {
                text: "Boot"
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Boot splash"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [["on", "On"], ["off", "Off"]]
                    Chip {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData[1]
                        active: (modelData[0] === "on") === bootCol.splashOn
                        onClicked: root.runInTerminal(["zere", "splash", modelData[0]])
                    }
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44
                visible: bootCol.splashOn

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Minimum time shown"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [["off", "None"], ["2", "2 s"], ["3", "3 s"], ["5", "5 s"]]
                    Chip {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData[1]
                        active: modelData[0] === (bootCol.hold === "" ? "off" : bootCol.hold)
                        onClicked: root.runInTerminal(["zere", "splash", "hold", modelData[0]])
                    }
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44
                visible: bootCol.splashOn

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Keep image until login"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Repeater {
                    model: [["off", "Off"], ["on", "On"]]
                    Chip {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData[1]
                        active: (modelData[0] === "on") === bootCol.retain
                        onClicked: root.runInTerminal(["zere", "splash", "retain", modelData[0]])
                    }
                }
            }

            Row {
                spacing: Theme.spaceMd
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 170
                    text: "Splash does not show?"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }
                Chip {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Create report"
                    onClicked: root.runInTerminal(["zere", "splash", "doctor"])
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "The splash is the animation shown while the system starts. The minimum time keeps it on screen at least that long and only waits for what is missing, so a slow boot is not delayed more. Off is the fastest boot. \"Keep image until login\" leaves the last picture on screen instead of flashing the text console (experimental, undo with Off). \"Create report\" writes a file about the boot to send when the splash does not show. A change opens a terminal that asks for your password and applies on the next boot; the buttons show the current state after reopening this page."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageWeather

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceSm

            SettingsTitle {
                text: "Weather"
            }

            SettingsField {
                width: parent.width
                label: "Location"
                placeholder: "automatic (by IP)"
                text: root.get("weather_location", "")
                onCommitted: value => root.set("weather_location", value.trim())
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "City name as understood by wttr.in, e.g. Madrid. Restart the shell (zere reload) to apply."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }

    Component {
        id: pageTheme

        Column {
            width: parent ? parent.width : 0
            spacing: Theme.spaceMd

            SettingsTitle {
                text: "Theme"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Fixed gray palette (dark or light, depending on the material); the only color is the accent, taken from the wallpaper. Ghostty, Dolphin and folders, Qt and GTK apps and Vesktop follow it."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            Flow {
                width: parent.width
                spacing: Theme.spaceSm

                Chip {
                    label: "Frosted light"
                    active: ShellState.style === "frostedLight"
                    onClicked: ShellState.setStyle("frostedLight")
                }
                Chip {
                    label: "Glass"
                    active: ShellState.style === "glass"
                    onClicked: ShellState.setStyle("glass")
                }
                Chip {
                    label: "Frosted deep"
                    active: ShellState.style === "frostedDeep"
                    onClicked: ShellState.setStyle("frostedDeep")
                }
                Chip {
                    label: "Paper light"
                    active: ShellState.style === "paperLight"
                    onClicked: ShellState.setStyle("paperLight")
                }
                Chip {
                    label: "Paper"
                    active: ShellState.style === "paper"
                    onClicked: ShellState.setStyle("paper")
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: ShellState.style === "frostedLight" ? "Light glass: white 50 %, blur 5." : ShellState.style === "glass" ? "Glass: very transparent, opacity 10 %, blur 2." : ShellState.style === "frostedDeep" ? "Deep glass: opacity 70 %, blur 5, white text." : ShellState.style === "paperLight" ? "Light paper: opaque, no transparency and no blur." : "Dark paper: opaque, no transparency and no blur (the smoothest)."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }

            Text {
                text: "Accent"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fg
            }

            Row {
                spacing: Theme.spaceSm

                Chip {
                    label: "From wallpaper"
                    active: ShellState.accent === "" && !ShellState.accentNone
                    onClicked: {
                        ShellState.accentNone = false;
                        ShellState.setAccent("");
                    }
                }
                Chip {
                    label: "Fixed (Colors)"
                    active: ShellState.accent !== "" && !ShellState.accentNone
                    onClicked: root.page = "colors"
                }
                Chip {
                    label: "None (gray)"
                    active: ShellState.accentNone
                    onClicked: ShellState.setAccentNone(true)
                }
            }

            Chip {
                icon: Theme.icons.image
                label: "Choose wallpaper"
                onClicked: {
                    root.visible = false;
                    ShellState.wallpaperPickerRequested();
                }
            }
        }
    }

    Component {
        id: pageAbout

        Column {
            id: aboutCol
            width: parent ? parent.width : 0
            spacing: Theme.spaceMd

            property string hyprVersion: ""
            property string qsVersion: ""
            property string osName: ""

            Process {
                running: true
                command: ["sh", "-c", "hyprctl version 2>/dev/null | head -n1; echo '--'; quickshell --version 2>/dev/null | head -n1; echo '--'; . /etc/os-release 2>/dev/null; echo \"$PRETTY_NAME\""]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const parts = text.split("--\n");
                        aboutCol.hyprVersion = (parts[0] || "").trim();
                        aboutCol.qsVersion = (parts[1] || "").trim();
                        aboutCol.osName = (parts[2] || "").trim();
                    }
                }
            }

            SettingsTitle {
                text: "About"
            }

            // Logo lockup (eye + ripples + wordmark).
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 280
                height: 246
                source: Qt.resolvedUrl("../assets/brand/logo-" + (Theme.isLight ? "black" : "white") + ".svg")
                sourceSize.width: 840
                sourceSize.height: 738
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Version " + (ShellState.version !== "" ? ShellState.version : "unknown")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLarge
                color: Theme.primary
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "A personal desktop for CachyOS, built on Hyprland and Quickshell."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fg
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.outline
            }

            Grid {
                width: parent.width
                columns: 2
                columnSpacing: Theme.spaceLg
                rowSpacing: Theme.spaceXs

                Repeater {
                    model: [
                        ["System", aboutCol.osName],
                        ["Compositor", aboutCol.hyprVersion],
                        ["Shell", aboutCol.qsVersion],
                        ["Profile", ShellState.profile],
                        ["Material", ShellState.style + " (text " + Theme.fg + ", white " + Theme.whiteText + ")"],
                        ["License", "GPL-3.0"]
                    ]

                    delegate: Row {
                        required property var modelData
                        spacing: Theme.spaceMd
                        width: (aboutCol.width - Theme.spaceLg) / 2
                        Text {
                            width: 84
                            text: modelData[0]
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSmall
                            color: Theme.low
                        }
                        Text {
                            width: parent.width - 84 - Theme.spaceMd
                            text: modelData[1] !== "" ? modelData[1] : "-"
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSmall
                            color: Theme.fg
                        }
                    }
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Settings:  ~/.config/zere/settings.lua\nYour overrides:  ~/.config/zere/config.lua\nState:  ~/.local/state/zere/\nErrors:  ~/.local/state/zere/errors.log\n\nRun `zere doctor` in a terminal to check versions and links."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
        }
    }
}
