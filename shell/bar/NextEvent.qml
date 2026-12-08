// Next calendar event (khal) next to the clock, e.g. "in 25 min · Standup".
// Shows a Join button when the event has a meeting link (Meet, Zoom, Teams...)
// and it starts within 10 minutes. Invisible without khal or events today.
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../services"

Row {
    id: root

    property var ev: null     // {start: Date, title, url}
    property real nowMs: Date.now()
    readonly property real minsLeft: ev ? (ev.start.getTime() - nowMs) / 60000 : 99999
    readonly property bool canJoin: ev !== null && ev.url !== "" && minsLeft <= 10 && minsLeft >= -30

    visible: ev !== null && minsLeft > -30 && minsLeft < 720
    spacing: Theme.spaceXs
    // A little air between the icons and the event text.
    leftPadding: Theme.spaceSm

    readonly property var urlRe: /https?:\/\/(meet\.google\.com|[\w.-]*zoom\.us|teams\.microsoft\.com|teams\.live\.com|[\w.-]*webex\.com|whereby\.com|meet\.jit\.si|discord\.gg)[^\s"'<>]*/

    function parse(txt) {
        const lines = txt.split("\n");
        let best = null;
        for (let i = 0; i < lines.length; i++) {
            const f = lines[i].split("|");
            if (f.length < 3)
                continue;
            const d = /^(\d{4})-(\d{2})-(\d{2})$/.exec(f[0]);
            const t = /^(\d{1,2}):(\d{2})/.exec(f[1]);
            if (!d || !t)
                continue;   // all-day events have no time
            const start = new Date(+d[1], +d[2] - 1, +d[3], +t[1], +t[2]);
            if (start.getTime() < Date.now() - 30 * 60000)
                continue;
            const m = urlRe.exec(f.slice(3).join(" "));
            if (best === null || start < best.start)
                best = {
                    start: start,
                    title: f[2],
                    url: m ? m[0] : ""
                };
        }
        ev = best;
    }

    Process {
        id: khal
        command: ["sh", "-c", "command -v khal >/dev/null 2>&1 && khal list --day-format '' --format '{start-date}|{start-time}|{title}|{location}|{url}|{description}' now 2d"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.nowMs = Date.now();
            if (new Date().getMinutes() % 5 === 0 || root.ev === null)
                if (!khal.running)
                    khal.running = true;
        }
    }

    BarText {
        anchors.verticalCenter: parent.verticalCenter
        text: {
            const m = Math.round(root.minsLeft);
            const when = m <= 0 ? "now" : (m < 60 ? "in " + m + " min" : "at " + Qt.formatTime(root.ev.start, "HH:mm"));
            return when + " · " + (root.ev ? root.ev.title : "");
        }
        font.pixelSize: Theme.barFontSmall
        elide: Text.ElideRight
        width: Math.min(implicitWidth, 200)
    }

    Rectangle {
        visible: root.canJoin
        anchors.verticalCenter: parent.verticalCenter
        width: joinText.implicitWidth + 14
        height: 20
        radius: 10
        color: Theme.primary

        Text {
            id: joinText
            anchors.centerIn: parent
            text: "Join"
            font.family: Theme.fontFamily
            font.weight: Theme.barWeight
            font.pixelSize: Theme.barFontSmall
            color: Theme.primaryText
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["xdg-open", root.ev.url])
        }
    }
}
