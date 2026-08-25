// Project Zere · Quickshell entry point.
//
// If something does not start, comment out the suspect module's line here
// to isolate it (each module lives in its own folder).
import Quickshell
import Quickshell.Io
import "bar"
import "launcher"
import "notifications"
import "osd"
import "dropdown"
import "session"
import "settings"
import "theme"
import "wallpaper"
import "clipboard"
import "services"

ShellRoot {
    // Starts the stats poller so temperature alerts work even without the Activity widget.
    // (referencing the singleton is what instantiates it)
    readonly property bool statsReady: SystemStats.detail === false || true

    // The bar lives only on the primary monitor: ZERE_PRIMARY_MONITOR (the
    // output name, e.g. DP-1), falling back to the first screen. Every other
    // screen still gets the wallpaper and the lock surface.
    Variants {
        // ZERE_NO_BAR=1 disables the bar (used by tools/bisect-shell.sh).
        model: {
            if (Quickshell.env("ZERE_NO_BAR") === "1")
                return [];
            const screens = Quickshell.screens;
            const want = Quickshell.env("ZERE_PRIMARY_MONITOR");
            for (let i = 0; i < screens.length; i++) {
                if (want && screens[i].name === want)
                    return [screens[i]];
            }
            return screens.length > 0 ? [screens[0]] : [];
        }

        Bar {
            required property var modelData
            screen: modelData
        }
    }

    Wallpaper {}
    Launcher {}
    Notifications {}
    Osd {}
    DropdownHost {}
    Session {}
    SettingsWindow {}
    WallpaperPicker {}
    ClipboardHistory {}

    // `quickshell -c zere ipc call theme toggle` (no shortcut; light/dark follows the palette)
    IpcHandler {
        target: "theme"

        function toggle(): void {
            ShellState.toggleMode();
        }
        // paper | paperLight | glass | frostedDeep | frostedLight (`zere style <name>`)
        function style(name: string): void {
            ShellState.setStyle(name);
        }
        // What the shell really uses (`zere diag`): to debug colors.
        function dump(): string {
            return "style=" + Theme.style + " whiteText=" + Theme.whiteText + " isLight=" + Theme.isLight
                + " fg=" + Theme.fg + " fgVariant=" + Theme.fgVariant
                + " low=" + Theme.low + " primary=" + Theme.primary + " panelFill=" + Theme.panelFill
                + " panelAlpha=" + Theme.panelAlpha + " t.hi=" + Theme.t["hi"] + " t.style=" + Theme.t["style"];
        }
    }
}
