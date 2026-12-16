pragma Singleton

// Persistent shell state (theme mode, wallpapers, do not disturb), the focused
// screen, and generation of the dynamic palette from the wallpaper.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/zere"
    // Wallpaper thumbnails (bin/zere-thumbs): <cache>/zere/thumbs/<md5 of the file path>.jpg, 480x270.
    readonly property string thumbDir: (Quickshell.env("XDG_CACHE_HOME") || (home + "/.cache")) + "/zere/thumbs"
    function thumbFor(path) {
        return "file://" + thumbDir + "/" + Qt.md5(path) + ".jpg";
    }
    readonly property string wallpaperDir: Quickshell.env("ZERE_WALLPAPER_DIR") || (home + "/Pictures/Wallpapers")

    // Machine profile, exported by the compositor config (ZERE_PROFILE):
    // "desktop" | "laptop" | "vm". Laptop-only widgets key off isLaptop.
    readonly property string profile: Quickshell.env("ZERE_PROFILE") || "desktop"
    readonly property bool isLaptop: profile === "laptop"

    // Persistent (state.json)
    // "auto" follows the wallpaper luminance; "dark" / "light" are fixed.
    property string mode: "auto"
    // Default wallpaper (fallback for screens without their own entry).
    property string wallpaper: ""
    // Per-screen overrides: { "DP-1": "/path/img.jpg", ... }
    property var wallpapers: ({})
    property bool dnd: false
    // "transparent" (no background) or "notch" (dark rounded islands hanging from the top edge).
    property string barStyle: "transparent"
    // Bar widgets right of the clock (Settings > Appearance).
    property bool showWeather: true
    // Material: frostedLight | frosted | frostedDeep | paperLight | paper.
    // The VM renders in software, so there the default is the opaque paper.
    readonly property var styleNames: ["paper", "paperLight", "glass", "frostedDeep", "frostedLight"]
    property string style: profile === "vm" ? "paper" : "glass"
    // Accent: "" follows the wallpaper, "#rrggbb" is fixed, accentNone = gray only.
    property bool accentNone: false
    // Live glass tuning (Settings > Theme): 0 / -1 = the style's own value.
    property int blurSize: 0
    property real glassAlpha: -1
    // Bar widgets and alerts added in v0.13 (Settings > Appearance).
    property bool showActivity: true
    property bool showVpn: true
    property bool tempSound: true
    property int tempWarn: 80
    property int tempCrit: 90
    // Accent color override "#rrggbb" ("" = colors come from the wallpaper).
    property string accent: ""
    property bool showMedia: true
    // Desktop-entry ids pinned in the launcher grid (max maxPinned).
    property var pinned: []
    // Launcher grid size: 3, 6 or 9 tiles (Settings > General).
    property int launcherSlots: 6
    readonly property int maxPinned: launcherSlots
    // Bar widgets that can be switched off (Settings > Bar).
    // Bar text color: "auto" (white or black from the wallpaper), "light" or "dark".
    property string barTextMode: "auto"
    property bool showTailscale: true
    property bool showBitwarden: false
    // Bitwarden: "official" opens the desktop app, "selfhosted" opens your own
    // server (Vaultwarden) in the browser.
    property string bitwardenMode: "official"
    property string bitwardenUrl: ""
    // Bitwarden CLI session key (memory only, never saved). Cleared after 5 minutes without use.
    property string bwSession: ""
    // Last email typed in the Bitwarden login form (memory only).
    property string bwEmail: ""
    // Vault entries kept in memory while unlocked ([{id, name, user, pw}]), so the panel opens at once. Cleared on lock
    // and by the auto-lock timer below. The session key already gives access to the whole vault, so this adds no new exposure.
    property var bwCache: []
    property double bwCacheAt: 0
    function bwTouch() {
        bwLockTimer.restart();
    }

    // Put a secret on the clipboard so Ctrl+V works as many times as needed. It lives here (not in the
    // dropdown, which closes right after copying) and reaches `wl-copy` only through the environment of
    // this one process. `--sensitive` tells clipboard managers (and our history, bin/zere-clip-store) to
    // keep it out; older wl-clipboard without that option falls back to a plain copy. After 30 s it is
    // cleared, but only if the clipboard still holds it (a later copy is never wiped).
    function copySecret(text) {
        if (text === "")
            return;
        copyProc.secret = text;
        copyProc.running = false;
        copyProc.running = true;
    }
    Process {
        id: copyProc
        property string secret: ""
        command: ["sh", "-c", [
            'printf %s "$ZERE_SECRET" | wl-copy --sensitive >/dev/null 2>&1 || printf %s "$ZERE_SECRET" | wl-copy >/dev/null 2>&1',
            'setsid -f sh -c \'sleep 30; [ "$(wl-paste -n 2>/dev/null)" = "$ZERE_SECRET" ] && wl-copy --clear\' >/dev/null 2>&1 </dev/null'
        ].join("\n")]
        environment: ({
                ZERE_SECRET: copyProc.secret
            })
        onRunningChanged: if (!running)
            secret = ""
    }
    Timer {
        id: bwLockTimer
        interval: 300000
        running: bwSession !== ""
        onTriggered: {
            bwSession = "";
            bwCache = [];
            Quickshell.execDetached(["bw", "lock"]);
        }
    }
    // ICS calendar links shown in the calendar dropdown (one per line).
    property var calendarFeeds: []
    // Raw ICS texts fetched from calendarFeeds (not persisted) and when.
    property var calendarRaw: []
    property real calendarAt: 0

    // Not persisted
    property bool caffeine: false   // inhibit idle / screen lock
    // Luminance (0..1) of the wallpaper strip under the bar (average over
    // screens); drives the bar's text color so a transparent bar stays
    // readable on any image.
    property real barLuma: 0.2
    // Average luminance (0..1) of the whole wallpapers; drives the auto mode.
    property real wallLuma: 0.2

    // The palette is a fixed dark gray one: only the accent changes.
    readonly property string effectiveMode: "dark"

    // The compositor reads effective_mode from state.json (border colors).
    property bool ready: false
    onEffectiveModeChanged: {
        if (ready) {
            save();
            reloadDebounce.restart();
        }
    }

    // Single dropdown hosted under the bar: "" (closed) | "calendar" |
    // "control" | "notifications" | "volume" | "network" | "tailscale".
    // dropdownX is the horizontal center of the opener, in screen pixels.
    property string dropdown: ""
    property real dropdownX: 0

    // Requests between modules
    signal lockRequested

    // Wallpaper windows that have drawn their picture, by screen name (set by Wallpaper.qml). `desktopDrawn` is true
    // once every screen has one: the lock screen waits for it after the password so unlocking never uncovers a
    // desktop that has not been painted yet (that would show as a black screen).
    property var wallDrawn: ({})
    function setWallDrawn(name, ok) {
        if (wallDrawn[name] === ok)
            return;
        const m = Object.assign({}, wallDrawn);
        m[name] = ok;
        wallDrawn = m;
    }
    readonly property bool desktopDrawn: {
        const s = Quickshell.screens;
        for (let i = 0; i < s.length; i++) {
            if (!wallDrawn[s[i].name])
                return false;
        }
        return true;
    }
    signal wallpaperPickerRequested
    // theme.json was just regenerated: the Theme singleton re-reads it at once.
    // Opens the Settings window (direct, no IPC/CLI involved).
    signal settingsRequested
    signal themeApplied

    // Screen of the focused monitor (for overlays, OSD and notifications).
    readonly property var focusedScreen: {
        const fm = Hyprland.focusedMonitor;
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (fm && Hyprland.monitorFor(screens[i]) === fm)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/state.json"
        blockLoading: true
        // Write synchronously and atomically: a reboot or reload right after a
        // change must never lose it or leave a half-written file.
        blockWrites: true
        atomicWrites: true
        printErrors: false
    }

    // Absolute path of the `zere` CLI: the shell must not depend on ~/.local/bin
    // being in its PATH (or on the symlink existing). Resolved once at startup.
    property string zereBin: "zere"
    Process {
        id: zereProbe
        command: ["sh", "-c", 'for c in "$HOME/.local/bin/zere" /usr/local/bin/zere /usr/bin/zere; do [ -x "$c" ] && { echo "$c"; exit 0; }; done; r=$(sed -n "s/^REPO=//p" "$HOME/.config/zere/install.env" 2>/dev/null | head -n1); case "$r" in "~"*) r="$HOME${r#"~"}";; esac; [ -x "$r/bin/zere" ] && echo "$r/bin/zere"; true']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p !== "" && p.charAt(0) === "/")
                    root.zereBin = p;
            }
        }
    }

    // Installed version (VERSION file of the repo / system copy).
    property string version: ""
    Process {
        id: versionProbe
        // The checkout is found from where the installed files point: the zere command, the Hyprland config link, the
        // shell config link, then the system copy. The first VERSION file that exists wins.
        command: ["sh", "-c", 'for l in "$HOME/.local/bin/zere" "$HOME/.config/hypr" "$HOME/.config/quickshell/zere"; do r="$(readlink -f "$l" 2>/dev/null)"; [ -n "$r" ] || continue; for d in "$(dirname "$r")" "$(dirname "$(dirname "$r")")"; do [ -f "$d/VERSION" ] && { tr -d "[:space:]" < "$d/VERSION"; exit 0; }; done; done; [ -f /usr/share/zere/VERSION ] && tr -d "[:space:]" < /usr/share/zere/VERSION; true']
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.version = text.trim()
        }
    }

    // Second copy of the wallpaper choice (plain text): used when state.json is
    // missing or lost it.
    FileView {
        id: wallFile
        path: root.stateDir + "/wallpaper.txt"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
    }

    // Debug trail (`zere diag` prints it): what was loaded / saved and when.
    function dbg(msg) {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1"; printf "%s %s\\n" "$(date +%F\\ %T)" "$2" >> "$1/state.log"; if [ "$(stat -c %s "$1/state.log")" -gt 50000 ]; then tail -n 100 "$1/state.log" > "$1/state.log.tmp" && mv "$1/state.log.tmp" "$1/state.log"; fi', "sh", stateDir, msg]);
    }

    Process {
        id: mkdir
        command: ["sh", "-c", 'mkdir -p "$1" && chmod 700 "$1"', "sh", root.stateDir]
    }

    // --- Wallpaper lookup ---------------------------------------------------

    function isVideo(path) {
        return /\.(mp4|webm|mkv|mov|gif)$/i.test(path || "");
    }

    // Wallpaper of a screen (its own entry or the default one).
    function wallpaperFor(screenName) {
        if (screenName && wallpapers && typeof wallpapers[screenName] === "string" && wallpapers[screenName] !== "")
            return wallpapers[screenName];
        return wallpaper;
    }

    function isVideoFor(screenName) {
        return isVideo(wallpaperFor(screenName));
    }

    // Image to draw for a screen: the wallpaper, or the extracted frame for a
    // video (still fallback when mpvpaper is not running).
    function stillFor(screenName) {
        const w = wallpaperFor(screenName);
        return isVideo(w) ? stateDir + "/frame.jpg" : w;
    }

    function anyVideo() {
        if (isVideo(wallpaper))
            return true;
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (isVideo(wallpaperFor(screens[i].name)))
                return true;
        }
        return false;
    }

    // Reference screen for the palette: the first one (stable, so moving the
    // focus between monitors does not regenerate the palette).
    readonly property string refScreenName: Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
    readonly property string refWallpaper: wallpaperFor(refScreenName)
    readonly property string staticImage: stillFor(refScreenName)
    readonly property bool videoActive: anyVideo()

    // --- Palette (matugen) and luminance probes -----------------------------

    // matugen writes only the wallpaper source color (source.txt); zere-theme does the rest.
    Process {
        id: generator
        // With an accent set (Settings > Theme) the palette comes from that color.
        command: root.accent !== "" ? ["matugen", "color", "hex", root.accent, "-c", root.home + "/.config/quickshell/zere/theme/matugen/config.toml"] : ["matugen", "image", root.staticImage, "--source-color-index", "0", "-c", root.home + "/.config/quickshell/zere/theme/matugen/config.toml"]
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("zere: matugen exited with code " + code + " (dynamic theme not updated)");
            applier.running = false;
            applier.running = true;
        }
    }

    // zere-theme: gray palette + darkened accent -> shell, Hyprland borders,
    // Ghostty, GTK (Thunar), folder icons, Vesktop.
    readonly property string applyScript: "export ZERE_STYLE='" + style + "' ZERE_ACCENT='" + accent + "' ZERE_ACCENT_NONE=" + (accentNone ? "1" : "0") + " ZERE_BLUR_SIZE=" + blurSize + " ZERE_GLASS_ALPHA=" + glassAlpha + "; " + "PATH=\"$HOME/.local/bin:$PATH\"; if command -v zere-theme >/dev/null 2>&1; then exec zere-theme apply; fi; d=$(dirname \"$(readlink -f \"$HOME/.local/bin/zere\")\"); exec \"$d/zere-theme\" apply"

    Process {
        id: applier
        // Resolves zere-theme even if ~/.local/bin is not in the shell's PATH.
        command: ["sh", "-c", root.applyScript]
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("zere: zere-theme exited with code " + code);
            root.themeApplied();
            reloadDebounce.restart();
        }
    }

    // Reload the compositor config so border colors follow the palette.
    Process {
        id: reloader
        command: ["hyprctl", "reload"]
    }

    Timer {
        id: reloadDebounce
        interval: 600
        onTriggered: {
            reloader.running = false;
            reloader.running = true;
        }
    }

    // Luminance via ImageMagick: one line "strip whole" per image, where
    // strip = top 8% of the image (under the bar), whole = full image.
    Process {
        id: lumaProbe
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                let sumStrip = 0;
                let sumWhole = 0;
                let n = 0;
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].trim().split(/\s+/);
                    const s = parseFloat(parts[0]);
                    const w = parseFloat(parts[1]);
                    if (!isNaN(s) && !isNaN(w)) {
                        sumStrip += s;
                        sumWhole += w;
                        n++;
                    }
                }
                if (n > 0) {
                    root.barLuma = Math.max(0, Math.min(1, sumStrip / n));
                    root.wallLuma = Math.max(0, Math.min(1, sumWhole / n));
                }
            }
        }
    }

    // Images to probe: one per screen (videos use the extracted frame).
    function probeList() {
        const out = [];
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            const p = stillFor(screens[i].name);
            if (p !== "" && out.indexOf(p) === -1)
                out.push(p);
        }
        if (out.length === 0 && wallpaper !== "")
            out.push(stillFor(""));
        return out;
    }

    function runProbes(withPalette) {
        if (withPalette) {
            generator.running = false;
            generator.running = true;
        }
        const list = probeList();
        if (list.length === 0)
            return;
        const script = [
            "for f in \"$@\"; do",
            "  s=$(magick \"$f\" -gravity north -crop 100%x8% +repage -resize '1x1!' -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null || convert \"$f\" -gravity north -crop 100%x8% +repage -resize '1x1!' -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null)",
            "  w=$(magick \"$f\" -resize '1x1!' -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null || convert \"$f\" -resize '1x1!' -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null)",
            "  echo \"$s $w\"",
            "done"
        ].join("\n");
        lumaProbe.running = false;
        lumaProbe.command = ["sh", "-c", script, "sh"].concat(list);
        lumaProbe.running = true;
    }

    // Copy a downscaled still of this user's wallpaper where the login screen
    // (running as another user) can read it. Does nothing unless the greeter is
    // installed (`zere greeter on` creates the shared folder).
    Process {
        id: greeterSync
    }

    function syncGreeterWallpaper() {
        const src = isVideo(refWallpaper) ? stateDir + "/frame.jpg" : refWallpaper;
        greeterSync.running = false;
        greeterSync.command = ["sh", "-c", 'f=/var/lib/zere-greeter/wallpapers/$(id -un).jpg; if [ -f "$f" ] && [ ! -L "$f" ] && [ -w "$f" ]; then magick "file:$1[0]" -resize 1920x1080^ -quality 85 jpg:- > "$f" 2>/dev/null; fi; true', "sh", src];
        greeterSync.running = true;
        avatarSync.running = false;
        avatarSync.running = true;
    }

    // Profile picture chosen in Settings: converted to ~/.face (square 256 px) and
    // copied for the login screen. Empty path removes it.
    property int avatarRev: 0
    Process {
        id: avatarSet
        onExited: (code, status) => {
            root.avatarRev++;
            avatarSync.running = false;
            avatarSync.running = true;
        }
    }
    function setAvatar(path) {
        let p = (path || "").trim();
        if (p.indexOf("~/") === 0)
            p = home + p.substring(1);
        avatarSet.running = false;
        if (p === "")
            avatarSet.command = ["sh", "-c", 'rm -f "$HOME/.face"; f=/var/lib/zere-greeter/avatars/$(id -un).png; [ -w "$f" ] && : > "$f"; true'];
        else
            avatarSet.command = ["sh", "-c", '[ -f "$1" ] && magick "file:$1[0]" -resize 256x256^ -gravity center -extent 256x256 "png:$HOME/.face"; true', "sh", p];
        avatarSet.running = true;
    }

    // Profile picture for the login screen: ~/.face (or ~/.face.icon), square 256 px.
    Process {
        id: avatarSync
        command: ["sh", "-c", 'f=/var/lib/zere-greeter/avatars/$(id -un).png; src=""; for c in "$HOME/.face" "$HOME/.face.icon"; do [ -f "$c" ] && src="$c" && break; done; if [ -n "$src" ] && [ -f "$f" ] && [ ! -L "$f" ] && [ -w "$f" ]; then magick "file:$src[0]" -resize 256x256^ -gravity center -extent 256x256 png:- > "$f" 2>/dev/null; fi; true']
    }

    // Recompute palette / luminance for the current wallpapers. For a video
    // on the reference screen the frame is extracted first.
    function refresh(withPalette) {
        if (refWallpaper === "")
            return;
        syncGreeterWallpaper();
        if (isVideo(refWallpaper)) {
            frameExtract.running = false;
            frameExtract.running = true;
            return;
        }
        runProbes(withPalette);
    }

    // First frame of the reference video, for matugen and the luminance probe.
    Process {
        id: frameExtract
        command: ["sh", "-c", "ffmpeg -y -loglevel error -ss 1 -i \"$1\" -frames:v 1 \"$2\" || ffmpeg -y -loglevel error -i \"$1\" -frames:v 1 \"$2\"", "sh", root.refWallpaper, root.stateDir + "/frame.jpg"]
        onExited: (code, status) => {
            if (code === 0)
                root.runProbes(true);
            else
                console.warn("zere: ffmpeg could not extract a frame (dynamic theme not updated)");
        }
    }

    // --- Fallback wallpaper ---------------------------------------------------

    // First image found in wallpaperDir (never a black desktop).
    property bool fallbackTried: false
    Process {
        id: finder
        command: ["sh", "-c", "find \"$1\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort | head -n 1", "sh", root.wallpaperDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                // Temporary fallback only: it is NOT saved, so a wallpaper that
                // was momentarily unreachable at boot is not forgotten.
                if (path !== "" && root.wallpaper === "") {
                    root.wallpaper = path;
                    root.applyVideo();
                    root.refresh(true);
                }
            }
        }
    }

    Process {
        id: exists
        command: ["test", "-f", root.wallpaper]
        onExited: (code, status) => {
            dbg("exists(" + root.wallpaper + ") exit " + code);
            if (code !== 0) {
                // Do not forget the saved choice: draw a fallback for now.
                const saved = root.wallpaper;
                root.wallpaper = "";
                root.findFallbackKeeping(saved);
            }
        }
    }

    property string keptWallpaper: ""
    function findFallbackKeeping(saved) {
        keptWallpaper = saved;
        findFallback();
    }

    function findFallback() {
        if (fallbackTried)
            return;
        fallbackTried = true;
        finder.running = true;
    }

    // --- Video / GIF wallpapers (mpvpaper) ---------------------------------

    // Set when mpvpaper fails to stay up: the shell then shows the frame as a still.
    property bool videoFailed: false
    property double videoStartedAt: 0

    // mpvpaper processes. -p pauses it when the wallpaper is hidden; -a FULL
    // extends that to fullscreen windows. Hardware decoding when available,
    // no audio, loop forever. Arguments are "<output> <file>" pairs: a single
    // "ALL" pair when no screen has its own wallpaper, otherwise one pair per
    // output that has a video.
    Process {
        id: videoPlayer
        onExited: (code, status) => {
            if (root.videoActive && Date.now() - root.videoStartedAt < 3000) {
                console.warn("zere: mpvpaper exited right away (is it installed? it comes with the Video and GIF wallpapers app of the installer); showing a still frame");
                root.videoFailed = true;
            }
        }
    }

    function videoPairs() {
        const pairs = [];
        const own = wallpapers ? Object.keys(wallpapers).length : 0;
        if (own === 0) {
            if (isVideo(wallpaper))
                pairs.push("ALL", wallpaper);
            return pairs;
        }
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            const w = wallpaperFor(screens[i].name);
            if (isVideo(w))
                pairs.push(screens[i].name, w);
        }
        return pairs;
    }

    function startVideo() {
        const pairs = videoPairs();
        if (pairs.length === 0)
            return;
        const script = "pkill -x mpvpaper; while [ $# -ge 2 ]; do mpvpaper -p -a FULL -o \"no-audio loop hwdec=auto-safe vo=gpu-next\" \"$1\" \"$2\" & shift 2; done; wait";
        videoStartedAt = Date.now();
        videoPlayer.running = false;
        videoPlayer.command = ["sh", "-c", script, "sh"].concat(pairs);
        videoPlayer.running = true;
    }

    Timer {
        id: videoStart
        interval: 300
        onTriggered: {
            if (root.videoActive)
                root.startVideo();
        }
    }

    // Start or stop the video wallpapers to match the current wallpapers.
    function applyVideo() {
        // Reset so the exit of the process we are stopping is not read as a crash.
        videoStartedAt = 0;
        videoPlayer.running = false;
        if (videoActive) {
            videoFailed = false;
            videoStart.restart();
        } else {
            killVideo.running = true;
        }
    }

    Process {
        id: killVideo
        command: ["pkill", "-x", "mpvpaper"]
    }

    // --- Lifecycle and persistence ------------------------------------------

    Component.onCompleted: {
        mkdir.running = true;
        try {
            load();
        } catch (e) {
            // A bad state file must never leave the shell half-started.
            console.warn("zere: load() failed: " + e);
            dbg("load FAILED: " + e);
        }
        if (wallpaper === "")
            findFallback();
        else
            exists.running = true;
        if (videoActive)
            applyVideo();
        refresh(false);
        ready = true;
    }

    function load() {
        let data = {};
        try {
            data = JSON.parse(stateFile.text());
        } catch (e) {
            data = {};
        }
        if (!data || typeof data !== "object")
            data = {};
        if (data.mode === "light" || data.mode === "dark" || data.mode === "auto")
            mode = data.mode;
        else
            mode = Quickshell.env("ZERE_THEME") === "light" ? "light" : "auto";
        if (typeof data.wallpaper === "string")
            wallpaper = data.wallpaper;
        let wf = "";
        try {
            wf = (wallFile.text() || "").trim();
        } catch (e) {
            wf = "";   // no wallpaper.txt yet: reading it must never abort load()
        }
        if (wallpaper === "" && wf !== "")
            wallpaper = wf;
        dbg("load wallpaper=" + wallpaper + " wallpaper.txt=" + wf);
        if (data.wallpapers && typeof data.wallpapers === "object") {
            const map = {};
            for (const k in data.wallpapers) {
                if (typeof data.wallpapers[k] === "string" && data.wallpapers[k] !== "")
                    map[k] = data.wallpapers[k];
            }
            wallpapers = map;
        }
        dnd = data.dnd === true;
        barStyle = data.bar_style === "notch" ? "notch" : "transparent";
        showWeather = data.show_weather !== false;
        style = styleNames.indexOf(data.style === "frosted" ? "glass" : data.style) >= 0 ? (data.style === "frosted" ? "glass" : data.style) : (profile === "vm" ? "paper" : "glass");
        accentNone = data.accent_none === true;
        blurSize = Number.isInteger(data.blur_size) && data.blur_size >= 0 && data.blur_size <= 24 ? data.blur_size : 0;
        glassAlpha = typeof data.glass_alpha === "number" && data.glass_alpha >= 0 && data.glass_alpha <= 1 ? data.glass_alpha : -1;
        showActivity = data.show_activity !== false;
        showVpn = data.show_vpn !== false;
        tempSound = data.temp_sound !== false;
        tempWarn = Number.isInteger(data.temp_warn) ? data.temp_warn : 80;
        tempCrit = Number.isInteger(data.temp_crit) ? data.temp_crit : 90;
        showMedia = data.show_media !== false;
        accent = typeof data.accent === "string" && /^#[0-9a-fA-F]{6}$/.test(data.accent) ? data.accent : "";
        launcherSlots = [3, 6, 9].indexOf(data.launcher_slots) >= 0 ? data.launcher_slots : 6;
        barTextMode = ["light", "dark"].indexOf(data.bar_text_mode) >= 0 ? data.bar_text_mode : "auto";
        showTailscale = data.show_tailscale !== false;
        showBitwarden = data.show_bitwarden === true;
        bitwardenMode = data.bitwarden_mode === "selfhosted" ? "selfhosted" : "official";
        bitwardenUrl = typeof data.bitwarden_url === "string" && /^https?:\/\//.test(data.bitwarden_url) ? data.bitwarden_url : "";
        if (Array.isArray(data.calendar_feeds))
            calendarFeeds = data.calendar_feeds.filter(x => typeof x === "string" && /^https:\/\//.test(x)).slice(0, 8);
        if (Array.isArray(data.pinned))
            pinned = data.pinned.filter(x => typeof x === "string").slice(0, 9);
    }

    function save() {
        const wp = keptWallpaper !== "" ? keptWallpaper : wallpaper;
        if (wp !== "")
            wallFile.setText(wp);
        dbg("save wallpaper=" + wp);
        stateFile.setText(JSON.stringify({
            mode: mode,
            effective_mode: effectiveMode,
            wallpaper: keptWallpaper !== "" ? keptWallpaper : wallpaper,
            wallpapers: wallpapers,
            dnd: dnd,
            bar_style: barStyle,
            show_weather: showWeather,
            style: style,
            show_activity: showActivity,
            show_vpn: showVpn,
            temp_sound: tempSound,
            temp_warn: tempWarn,
            temp_crit: tempCrit,
            show_media: showMedia,
            accent: accent,
            accent_none: accentNone,
            blur_size: blurSize,
            glass_alpha: glassAlpha,
            pinned: pinned,
            launcher_slots: launcherSlots,
            bar_text_mode: barTextMode,
            show_tailscale: showTailscale,
            show_bitwarden: showBitwarden,
            bitwarden_mode: bitwardenMode,
            bitwarden_url: bitwardenUrl,
            calendar_feeds: calendarFeeds
        }, null, 2));
    }

    // name: one of styleNames
    function setStyle(name) {
        if (styleNames.indexOf(name) < 0)
            return;
        style = name;
        save();
        applier.running = false;
        applier.running = true;
    }

    function openDropdown(name, x) {
        dropdownX = x;
        dropdown = name;
    }

    function closeDropdown() {
        dropdown = "";
    }

    // Opening the one that is already open closes it.
    function toggleDropdown(name, x) {
        if (dropdown === name)
            closeDropdown();
        else
            openDropdown(name, x);
    }

    function isPinned(id) {
        return pinned.indexOf(id) !== -1;
    }

    // Pin or unpin a desktop entry; returns false if the grid is full.
    function togglePin(id) {
        const list = pinned.slice();
        const i = list.indexOf(id);
        if (i !== -1) {
            list.splice(i, 1);
        } else {
            if (list.length >= maxPinned)
                return false;
            list.push(id);
        }
        pinned = list;
        save();
        return true;
    }

    // Do not disturb schedule ("HH:MM-HH:MM" from ZERE_DND_SCHEDULE). DND is
    // switched only when the schedule crosses its start or stop time, so a
    // manual toggle in between is respected.
    readonly property string dndSchedule: Quickshell.env("ZERE_DND_SCHEDULE") || ""
    property int _dndLastState: -1

    function _minutes(s) {
        const m = /^(\d{1,2}):(\d{2})$/.exec(s);
        return m ? parseInt(m[1]) * 60 + parseInt(m[2]) : -1;
    }

    function checkDndSchedule() {
        const parts = dndSchedule.split("-");
        if (parts.length !== 2)
            return;
        const a = _minutes(parts[0]);
        const b = _minutes(parts[1]);
        if (a < 0 || b < 0 || a === b)
            return;
        const now = new Date();
        const t = now.getHours() * 60 + now.getMinutes();
        const inside = a < b ? (t >= a && t < b) : (t >= a || t < b);
        const st = inside ? 1 : 0;
        if (st !== _dndLastState) {
            const first = _dndLastState === -1;
            _dndLastState = st;
            // On startup only turn it on when inside the window.
            if (!first || inside)
                setDnd(inside);
        }
    }

    Timer {
        interval: 60000
        running: ShellState.dndSchedule !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: ShellState.checkDndSchedule()
    }

    // Generic setter for the simple preferences above: setPref("showVpn", false).
    function setPref(name, v) {
        if (["showActivity", "showVpn", "tempSound", "tempWarn", "tempCrit", "showTailscale", "showBitwarden"].indexOf(name) < 0)
            return;
        root[name] = v;
        save();
    }

    function setBarTextMode(m) {
        barTextMode = ["light", "dark"].indexOf(m) >= 0 ? m : "auto";
        save();
    }

    function setLauncherSlots(n) {
        if ([3, 6, 9].indexOf(n) < 0)
            return;
        launcherSlots = n;
        pinned = pinned.slice(0, n);
        save();
    }

    function setBitwarden(mode, url) {
        bitwardenMode = mode === "selfhosted" ? "selfhosted" : "official";
        bitwardenUrl = /^https?:\/\//.test(url) ? url.trim() : "";
        save();
    }

    // Text with one ICS link per line (or separated by spaces / commas).
    function setCalendarFeeds(text) {
        calendarFeeds = text.split(/[\s,]+/).filter(x => /^https:\/\/\S+$/.test(x)).slice(0, 8);
        calendarRaw = [];
        calendarAt = 0;
        save();
    }

    function setAccentNone(v) {
        accentNone = v;
        save();
        applier.running = false;
        applier.running = true;
    }

    function setAccent(hex) {
        if (hex !== "" && !/^#[0-9a-fA-F]{6}$/.test(hex))
            return;
        accent = hex;
        accentNone = false;
        save();
        // With a manual accent matugen is not needed; "" goes back to the wallpaper.
        if (hex === "") {
            generator.running = false;
            generator.running = true;
        } else {
            applier.running = false;
            applier.running = true;
        }
    }

    function setShowWeather(v) {
        showWeather = v;
        save();
    }

    function setShowMedia(v) {
        showMedia = v;
        save();
    }

    function setBarStyle(v) {
        barStyle = v === "notch" ? "notch" : "transparent";
        save();
    }

    function setDnd(v) {
        dnd = v;
        save();
    }

    // --- Night light (hyprsunset through compositor/scripts/zere-night) ----------
    property bool nightOn: false
    readonly property string nightScript: Quickshell.env("HOME") + "/.config/hypr/scripts/zere-night"

    function nightRefresh() {
        nightStatus.running = false;
        nightStatus.running = true;
    }
    function nightToggle() {
        nightOn = !nightOn;   // optimistic; the real state is read back right after
        nightRun.command = [nightScript, "toggle"];
        nightRun.running = false;
        nightRun.running = true;
    }
    function nightApplySettings() {
        nightRun.command = [nightScript, "apply"];
        nightRun.running = false;
        nightRun.running = true;
    }

    // --- Lock and screen-off when idle (hypridle through compositor/scripts/zere-idle) --------
    readonly property string idleScript: Quickshell.env("HOME") + "/.config/hypr/scripts/zere-idle"
    function idleApplySettings() {
        idleRun.running = false;
        idleRun.running = true;
    }
    Process {
        id: idleRun
        command: [ShellState.idleScript, "apply"]
    }

    Process {
        id: nightStatus
        command: [ShellState.nightScript, "status"]
        stdout: StdioCollector {
            onStreamFinished: ShellState.nightOn = text.trim() === "on"
        }
    }
    Process {
        id: nightRun
        onExited: nightSoon.restart()
    }
    Timer {
        id: nightSoon
        interval: 500
        onTriggered: ShellState.nightRefresh()
    }
    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: ShellState.nightRefresh()
    }

    // screenName empty = all screens (clears per-screen overrides).
    function setWallpaper(path, screenName = "") {
        keptWallpaper = "";
        if (screenName === "") {
            wallpaper = path;
            wallpapers = ({});
        } else {
            const map = {};
            for (const k in wallpapers)
                map[k] = wallpapers[k];
            map[screenName] = path;
            wallpapers = map;
            if (wallpaper === "")
                wallpaper = path;
        }
        save();
        applyVideo();
        refresh(true);
    }
}
