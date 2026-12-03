pragma Singleton

// Project Zere · design tokens.
//
// Fixed neutral gray palettes (dark / light) + ONE accent (hue from the
// wallpaper, fixed OKLCH lightness/chroma). Five materials:
// frostedLight, frosted, frostedDeep, paperLight, paper. Everything is computed
// by bin/zere-theme into ~/.local/state/zere/theme.json, hot-reloaded here.
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"

Singleton {
    id: root

    readonly property string style: ShellState.style
    readonly property bool isLight: style === "frostedLight" || style === "paperLight"
    readonly property bool isDark: !isLight
    readonly property string mode: isLight ? "light" : "dark"
    readonly property bool paper: style === "paper" || style === "paperLight"
    readonly property bool glass: !paper

    // Values from theme.json (zere-theme).
    property var t: ({})
    function pick(key, fallback) {
        const v = t[key];
        return (typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v)) ? v : fallback;
    }
    function num(key, fallback) {
        const v = t[key];
        return (typeof v === "number" && isFinite(v)) ? v : fallback;
    }

    // Grays
    readonly property color s0: pick("s0", "#050607")
    readonly property color base: pick("s1", "#0d0e10")
    readonly property color surface: pick("s2", "#161719")
    readonly property color surfaceVariant: pick("s3", "#202224")
    readonly property color surfaceHigh: pick("s4", "#2c2e30")
    readonly property color outline: pick("line", "#37383a")
    // frostedDeep: pure white text/icons/numbers, forced here too so it does not depend on theme.json being fresh.
    readonly property bool whiteText: style === "frostedDeep" || style === "paper"
    readonly property color fg: whiteText ? Qt.rgba(1, 1, 1, 1) : pick("hi", "#edeef0")
    readonly property color fgVariant: whiteText ? Qt.rgba(0.95, 0.95, 0.95, 1) : pick("mid", "#b9bbbd")
    readonly property color low: whiteText ? Qt.rgba(0.84, 0.84, 0.84, 1) : pick("low", "#8d8f92")
    readonly property color error: pick("err", "#f98f87")
    readonly property color errorFill: pick("errFill", "#4f1a18")
    readonly property color errorText: error

    // Accent: only marks active things.
    readonly property color acc: pick("acc", "#1d355b")
    readonly property color accHi: pick("accHi", "#294778")
    readonly property color accentEdge: pick("accEdge", "#4a71b1")
    readonly property color accentInk: pick("accInk", "#acccff")
    // primary = the bright "ink" (active icons, lines, slider, switch). Text on
    // an ink-filled badge uses primaryText.
    readonly property color primary: accentInk
    readonly property color primaryHover: accHi
    readonly property color primaryText: base

    // Material: panel fill / border / selection.
    readonly property color panelFill: pick("panelFill", "#161719")
    readonly property real panelAlpha: num("panelAlpha", 1.0)
    readonly property color panelBackground: Qt.alpha(panelFill, panelAlpha)
    readonly property color panelBorder: Qt.alpha(pick("panelBorderColor", "#37383a"), num("panelBorderAlpha", 1.0))
    readonly property color barBackground: panelBackground
    readonly property color barBorder: panelBorder
    readonly property color selectFill: Qt.alpha(pick("selectFill", "#1d355b"), num("selectFillAlpha", 1.0))
    readonly property color selectBorder: Qt.alpha(pick("selectBorder", "#4a71b1"), num("selectBorderAlpha", 1.0))
    // Text/icons on a selected element: the ink on dark glass, ink on acc fills.
    readonly property color selectText: accentInk
    readonly property color hover: Qt.alpha(fg, 0.10)
    readonly property color scrim: isLight ? Qt.alpha("#ffffff", 0.45) : Qt.alpha(s0, 0.32)

    // Transparent bar (no background): text follows the wallpaper luminance
    // under it so it stays readable on any image.
    readonly property bool barTextDark: ShellState.barStyle === "notch" ? false : ShellState.barTextMode === "dark" ? true : (ShellState.barTextMode === "light" ? false : ShellState.barLuma > 0.55)
    readonly property color barText: barTextDark ? "#1d1b20" : "#fdfbff"
    readonly property color barTextOutline: Qt.alpha(barTextDark ? "#ffffff" : "#000000", 0.35)

    // Notch bar style: dark rounded islands (the text on them is always light).
    readonly property color notchBackground: Qt.alpha("#1a1a1d", 0.96)
    readonly property int notchRadius: 14
    readonly property int barHeight: 28
    readonly property int barMarginTop: 0
    readonly property int barMarginSide: 12

    // Shapes: 22/14 glass, 20/12 paper
    readonly property int radiusLarge: paper ? 20 : 22
    readonly property int radiusMedium: paper ? 12 : 14
    readonly property int radiusSmall: paper ? 8 : 10

    // Spacing
    readonly property int spaceXs: 4
    readonly property int spaceSm: 8
    readonly property int spaceMd: 12
    readonly property int spaceLg: 16

    // Typography (ttf-jetbrains-mono-nerd is in packages.txt)
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property string fontDisplay: fontFamily
    readonly property int fontSmall: 12
    readonly property int fontNormal: 14
    readonly property int fontLarge: 18
    readonly property int fontIcon: 16
    // Bar: smaller and thinner than the rest of the shell.
    readonly property int barFontNormal: 12
    readonly property int barFontSmall: 10
    readonly property int barFontIcon: 13
    readonly property int barWeight: Font.Light

    // Icons (Material Design glyphs from Nerd Fonts)
    readonly property var icons: ({
        volume: String.fromCodePoint(0xF057E),
        volumeMuted: String.fromCodePoint(0xF0581),
        wifi: String.fromCodePoint(0xF05A9),
        wifiOff: String.fromCodePoint(0xF05AA),
        ethernet: String.fromCodePoint(0xF0200),
        bluetooth: String.fromCodePoint(0xF00AF),
        bluetoothOff: String.fromCodePoint(0xF00B2),
        bell: String.fromCodePoint(0xF009A),
        bellOff: String.fromCodePoint(0xF009B),
        search: String.fromCodePoint(0xF0349),
        theme: String.fromCodePoint(0xF050E),
        image: String.fromCodePoint(0xF02E9),
        close: String.fromCodePoint(0xF0156),
        lock: String.fromCodePoint(0xF033E),
        logout: String.fromCodePoint(0xF0343),
        sleep: String.fromCodePoint(0xF0594),
        restart: String.fromCodePoint(0xF0709),
        power: String.fromCodePoint(0xF0425),
        settings: String.fromCodePoint(0xF0493),
        battery: String.fromCodePoint(0xF0079),
        batteryCharging: String.fromCodePoint(0xF0084),
        batteryLow: String.fromCodePoint(0xF0083),
        brightness: String.fromCodePoint(0xF00DF),
        // Settings sidebar (MDI)
        palette: String.fromCodePoint(0xF03D8),
        swatch: String.fromCodePoint(0xF08B5),
        grid: String.fromCodePoint(0xF0570),
        keyboard: String.fromCodePoint(0xF030C),
        monitor: String.fromCodePoint(0xF0379),
        chart: String.fromCodePoint(0xF012A),
        command: String.fromCodePoint(0xF01CE),
        calendar: String.fromCodePoint(0xF00ED),
        cloud: String.fromCodePoint(0xF0595),
        info: String.fromCodePoint(0xF02FD)
    })

    // Animations
    readonly property int animFast: 120
    readonly property int animMedium: 250
    readonly property int animSlow: 400
    readonly property int easeOut: Easing.OutCubic

    // --- theme.json (zere-theme) ----------------------------------------------

    FileView {
        id: themeFile
        path: ShellState.stateDir + "/theme.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload();
            root.applyTheme();
        }
    }

    // Re-read at once when zere-theme finishes (does not rely only on the file watcher).
    Connections {
        target: ShellState
        function onThemeApplied() {
            themeFile.reload();
            root.applyTheme();
        }
    }

    Component.onCompleted: applyTheme()

    function applyTheme() {
        try {
            const d = JSON.parse(themeFile.text());
            if (d && typeof d === "object")
                t = d;
        } catch (e) {
            // No theme.json yet: the defaults above are used.
        }
    }
}
