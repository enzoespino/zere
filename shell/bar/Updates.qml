// Pending-updates indicator: just an icon (same color as the rest of the bar),
// shown only when something can be updated. The number lives in the dropdown.
// `zere updates-count` prints `repo=N aur=M`. Checked at start and hourly.
// The click (opening the updates dropdown) is handled by the BarItem around it.
import QtQuick
import Quickshell.Io
import "../theme"

Item {
    id: root

    implicitWidth: 24
    implicitHeight: 24

    property int repo: 0
    property int aur: 0
    readonly property int total: repo + aur

    function check() {
        if (!counter.running)
            counter.running = true;
    }

    Component.onCompleted: check()

    Timer {
        interval: 3600000
        running: true
        repeat: true
        onTriggered: root.check()
    }

    Process {
        id: counter
        command: ["sh", "-c", "zere updates-count 2>/dev/null || ~/.local/bin/zere updates-count 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.match(/repo=(\d+)/);
                const a = text.match(/aur=(\d+)/);
                root.repo = r ? parseInt(r[1]) : 0;
                root.aur = a ? parseInt(a[1]) : 0;
            }
        }
    }

    Text {
        anchors.centerIn: parent
        // MDI update
        text: String.fromCodePoint(0xF06B0)
        font.family: Theme.fontFamily
        font.weight: Theme.barWeight
        font.pixelSize: Theme.barFontIcon
        color: Theme.barText
        style: Text.Outline
        styleColor: Theme.barTextOutline
    }
}
