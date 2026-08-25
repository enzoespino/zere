// System statistics service (singleton): reads the `zere stats --daemon` stream, exposes the
// recent history for the Activity graph and raises the temperature alerts (notification
// and optional sound) even when the Activity dropdown is closed.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    // True while the Activity dropdown is open: faster polling and processes.
    property bool detail: false

    property var data: ({})
    property real cpu: 0
    property real ramPct: 0
    property real gpuPct: -1        // -1 = no GPU data
    property var temps: []
    property real maxTemp: -1
    property int level: 0           // 0 normal, 1 warm (>= warn), 2 critical (>= crit)
    property var cpuHist: []
    property var ramHist: []
    property var gpuHist: []

    // Alerts
    property real snoozeUntil: 0
    readonly property bool snoozed: Date.now() < snoozeUntil
    property int _lastLevel: 0

    function parse(txt) {
        let d;
        try {
            d = JSON.parse(txt);
        } catch (e) {
            return;
        }
        data = d;
        cpu = d.cpu || 0;
        ramPct = d.mem && d.mem.total ? 100 * d.mem.used / d.mem.total : 0;
        gpuPct = d.gpu && d.gpu.util !== undefined ? d.gpu.util : -1;
        temps = d.temps || [];
        let m = -1;
        for (let i = 0; i < temps.length; i++)
            m = Math.max(m, temps[i].temp);
        maxTemp = m;
        if (d.hist) {
            cpuHist = d.hist.cpu || [];
            ramHist = d.hist.ram || [];
            gpuHist = d.hist.gpu || [];
        }
        updateLevel();
    }

    function updateLevel() {
        const lv = maxTemp < 0 ? 0 : (maxTemp >= ShellState.tempCrit ? 2 : (maxTemp >= ShellState.tempWarn ? 1 : 0));
        if (lv > _lastLevel && !snoozed)
            alertNow(lv);
        // Re-arm once it cooled 5 degrees below the level that fired.
        if (lv < _lastLevel && maxTemp < (_lastLevel === 2 ? ShellState.tempCrit : ShellState.tempWarn) - 5)
            _lastLevel = lv;
        else if (lv > _lastLevel)
            _lastLevel = lv;
        level = lv;
    }

    function hottest() {
        let best = null;
        for (let i = 0; i < temps.length; i++)
            if (best === null || temps[i].temp > best.temp)
                best = temps[i];
        return best;
    }

    function alertNow(lv) {
        const h = hottest();
        const what = h ? h.group + " " + Math.round(h.temp) + "°C" : Math.round(maxTemp) + "°C";
        Quickshell.execDetached(["notify-send", "-a", "Zere", "-u", lv === 2 ? "critical" : "normal", "-i", "dialog-warning", lv === 2 ? "Critical temperature" : "High temperature", what + " (limit " + (lv === 2 ? ShellState.tempCrit : ShellState.tempWarn) + "°C)"]);
        if (ShellState.tempSound)
            playSound(lv === 2 ? "dialog-error" : "dialog-warning");
    }

    function playSound(name) {
        const f = "/usr/share/sounds/freedesktop/stereo/" + name + ".oga";
        Quickshell.execDetached(["sh", "-c", 'pw-play "$1" 2>/dev/null || paplay "$1" 2>/dev/null || true', "sh", f]);
    }

    function testSound() {
        playSound("dialog-warning");
    }

    function snooze(hours) {
        snoozeUntil = Date.now() + hours * 3600000;
    }

    // `zere stats --daemon`: one long-running process that prints a JSON line per sample (and keeps the
    // history), instead of spawning a new process every few seconds. It exits when the shell does.
    Process {
        id: daemon
        command: [ShellState.zereBin, "stats", "--daemon"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => root.parse(line)
        }
        onRunningChanged: {
            if (running)
                root.sendMode();
            else
                restart.start();
        }
    }

    // Restart if it dies (e.g. a crash); the delay avoids a tight loop.
    Timer {
        id: restart
        interval: 5000
        onTriggered: daemon.running = true
    }

    function sendMode() {
        if (daemon.running)
            daemon.write((root.detail ? "detail" : "light") + "\n");
    }
    onDetailChanged: sendMode()
}
