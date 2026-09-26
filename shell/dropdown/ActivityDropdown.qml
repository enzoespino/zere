// Activity dropdown: a small performance panel. Bars for CPU, memory and GPU,
// temperatures, network and disk rates.
// Alert settings (sound, thresholds, snooze) live in Settings > Activity.
import QtQuick
import Quickshell
import "../common"
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 260
    implicitHeight: col.implicitHeight + Theme.spaceXs * 2

    Component.onCompleted: SystemStats.detail = true
    Component.onDestruction: SystemStats.detail = false

    function fmtBytes(b) {
        if (b >= 1073741824)
            return (b / 1073741824).toFixed(1) + " GB";
        if (b >= 1048576)
            return (b / 1048576).toFixed(0) + " MB";
        return (b / 1024).toFixed(0) + " KB";
    }
    function fmtRate(b) {
        if (b >= 1048576)
            return (b / 1048576).toFixed(1) + " MB/s";
        return (b / 1024).toFixed(0) + " KB/s";
    }
    function tone(t) {
        return t >= ShellState.tempCrit ? Theme.error : (t >= ShellState.tempWarn ? "#f9a825" : Theme.primary);
    }

    // One entry per component (hottest sensor of each group: CPU, GPU, Disk).
    readonly property var tempGroups: {
        const best = {};
        const order = [];
        const l = SystemStats.temps;
        for (let i = 0; i < l.length; i++) {
            const g = l[i].group;
            if (best[g] === undefined) {
                best[g] = l[i].temp;
                order.push(g);
            } else if (l[i].temp > best[g])
                best[g] = l[i].temp;
        }
        return order.map(g => ({
                    group: g,
                    temp: best[g]
                }));
    }

    // Label, value and a thin progress bar (frac 0..1).
    component Meter: Item {
        id: m
        property string label: ""
        property string value: ""
        property real frac: 0
        property color tint: Theme.primary

        width: parent ? parent.width : 0
        height: 30

        Text {
            anchors.left: parent.left
            anchors.top: parent.top
            text: m.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }
        Text {
            anchors.right: parent.right
            anchors.top: parent.top
            text: m.value
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            font.bold: true
            color: Theme.fg
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 5
            radius: 2.5
            color: Qt.alpha(Theme.fg, 0.12)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, m.frac))
                height: parent.height
                radius: 2.5
                color: m.tint
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.animMedium
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    // Last minutes of CPU, memory and GPU as thin lines (values 0..100 from the stats daemon).
    component Graph: Canvas {
        id: g
        width: parent ? parent.width : 0
        height: 44
        property var series: [
            {
                data: SystemStats.cpuHist,
                color: Theme.primary
            },
            {
                data: SystemStats.ramHist,
                color: Theme.fg
            },
            {
                data: SystemStats.gpuPct >= 0 ? SystemStats.gpuHist : [],
                color: Theme.low
            }
        ]
        onSeriesChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.clearRect(0, 0, width, height);
            c.fillStyle = Qt.alpha(Theme.fg, 0.06);
            c.fillRect(0, 0, width, height);
            for (let s = 0; s < series.length; s++) {
                const d = series[s].data;
                if (!d || d.length < 2)
                    continue;
                c.strokeStyle = series[s].color;
                c.lineWidth = 1.5;
                c.beginPath();
                for (let i = 0; i < d.length; i++) {
                    const x = width * i / 89 + (width - width * (d.length - 1) / 89);
                    const y = height - 2 - (height - 4) * Math.max(0, Math.min(100, d[i])) / 100;
                    if (i === 0)
                        c.moveTo(x, y);
                    else
                        c.lineTo(x, y);
                }
                c.stroke();
            }
        }
    }

    component Heading: Text {
        topPadding: Theme.spaceXs
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSmall
        font.bold: true
        font.letterSpacing: 0.6
        color: Theme.fgVariant
    }

    Column {
        id: col
        x: 0
        y: Theme.spaceXs
        width: parent.width
        spacing: Theme.spaceXs

        Text {
            text: "Performance"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Meter {
            label: "CPU"
            value: Math.round(SystemStats.cpu) + "%"
            frac: SystemStats.cpu / 100
        }
        Meter {
            label: "Memory"
            value: SystemStats.data.mem ? root.fmtBytes(SystemStats.data.mem.used) + " / " + root.fmtBytes(SystemStats.data.mem.total) : ""
            frac: SystemStats.ramPct / 100
        }
        Meter {
            visible: SystemStats.gpuPct >= 0
            height: visible ? 30 : 0
            label: "GPU"
            value: Math.round(SystemStats.gpuPct) + "%" + (SystemStats.data.gpu && SystemStats.data.gpu.mem_total ? " · " + root.fmtBytes(SystemStats.data.gpu.mem_used) : "")
            frac: SystemStats.gpuPct / 100
        }

        Graph {}
        Text {
            text: "Accent: CPU · White: memory" + (SystemStats.gpuPct >= 0 ? " · Grey: GPU" : "")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall - 1
            color: Theme.fgVariant
        }

        Heading {
            visible: root.tempGroups.length > 0
            text: "TEMPERATURES"
        }
        Repeater {
            model: root.tempGroups
            Meter {
                required property var modelData
                label: modelData.group
                value: Math.round(modelData.temp) + "°C"
                frac: modelData.temp / 100
                tint: root.tone(modelData.temp)
            }
        }
        Text {
            visible: root.tempGroups.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: "No temperature sensors found. CPU and AMD GPU need the kernel sensor drivers (install lm_sensors, run sensors-detect); NVIDIA needs nvidia-utils."
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSmall
            color: Theme.fgVariant
        }

        Heading {
            text: "NETWORK AND DISK"
        }
        Item {
            width: parent.width
            height: 18
            Text {
                text: "Network"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
            Text {
                anchors.right: parent.right
                text: SystemStats.data.net ? "↓ " + root.fmtRate(SystemStats.data.net.rx) + "  ↑ " + root.fmtRate(SystemStats.data.net.tx) : ""
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fg
            }
        }
        Item {
            width: parent.width
            height: 18
            Text {
                text: "Disk"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fgVariant
            }
            Text {
                anchors.right: parent.right
                text: SystemStats.data.net ? "R " + root.fmtRate(SystemStats.data.net.read) + "  W " + root.fmtRate(SystemStats.data.net.write) : ""
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: Theme.fg
            }
        }
        Meter {
            visible: !!SystemStats.data.storage
            height: visible ? 30 : 0
            label: "Storage"
            value: SystemStats.data.storage ? root.fmtBytes(SystemStats.data.storage.used) + " / " + root.fmtBytes(SystemStats.data.storage.total) : ""
            frac: SystemStats.data.storage && SystemStats.data.storage.total ? SystemStats.data.storage.used / SystemStats.data.storage.total : 0
            tint: frac > 0.9 ? Theme.error : Theme.primary
        }
    }
}
