// Calendar dropdown (compact): month grid (Monday first) with a dot under the
// days that have events, today's date, upcoming events, and a quick add.
// Events come from the ICS links of Settings > Calendar (read-only; simple
// recurrence rules are expanded) and from khal when it is installed.
import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../theme"
import "../services"

Item {
    id: root

    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["M", "T", "W", "T", "F", "S", "S"]
    readonly property var weekdayShort: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property var today: clock.date
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()

    // 42 cells (6 weeks): day number, or 0 for days outside the month.
    readonly property var cells: {
        const first = new Date(viewYear, viewMonth, 1);
        const offset = (first.getDay() + 6) % 7;
        const days = new Date(viewYear, viewMonth + 1, 0).getDate();
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = i - offset + 1;
            out.push(d >= 1 && d <= days ? d : 0);
        }
        return out;
    }

    readonly property bool viewingCurrentMonth: today.getFullYear() === viewYear && today.getMonth() === viewMonth

    function isoWeek(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil(((d - yearStart) / 86400000 + 1) / 7);
    }

    function shiftMonth(delta) {
        let m = viewMonth + delta;
        let y = viewYear;
        while (m < 0) {
            m += 12;
            y -= 1;
        }
        while (m > 11) {
            m -= 12;
            y += 1;
        }
        viewMonth = m;
        viewYear = y;
    }

    // --- ICS parsing -------------------------------------------------------------
    // Parsed events: { start: Date, allDay, title, rule: {...} | null }
    property var icsEvents: []

    function icsDate(v) {
        const m = /^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$/.exec(v.trim());
        if (!m)
            return null;
        const y = +m[1], mo = +m[2] - 1, d = +m[3];
        if (m[4] === undefined)
            return {
                date: new Date(y, mo, d),
                allDay: true
            };
        const h = +m[4], mi = +m[5], se = +(m[6] || 0);
        return {
            date: m[7] ? new Date(Date.UTC(y, mo, d, h, mi, se)) : new Date(y, mo, d, h, mi, se),
            allDay: false
        };
    }

    function parseRule(v) {
        const r = {
            freq: "",
            interval: 1,
            count: 0,
            until: null,
            byday: []
        };
        const parts = v.split(";");
        const days = {
            SU: 0,
            MO: 1,
            TU: 2,
            WE: 3,
            TH: 4,
            FR: 5,
            SA: 6
        };
        for (let i = 0; i < parts.length; i++) {
            const kv = parts[i].split("=");
            if (kv[0] === "FREQ")
                r.freq = kv[1];
            else if (kv[0] === "INTERVAL")
                r.interval = Math.max(1, parseInt(kv[1]) || 1);
            else if (kv[0] === "COUNT")
                r.count = parseInt(kv[1]) || 0;
            else if (kv[0] === "UNTIL") {
                const u = root.icsDate(kv[1] || "");
                if (u)
                    r.until = u.date;
            } else if (kv[0] === "BYDAY") {
                const ds = (kv[1] || "").split(",");
                for (let j = 0; j < ds.length; j++) {
                    const k = ds[j].replace(/^[+-]?\d+/, "");
                    if (days[k] !== undefined)
                        r.byday.push(days[k]);
                }
            }
        }
        return r.freq ? r : null;
    }

    function parseIcs(text) {
        const out = [];
        // Unfold continued lines.
        const lines = text.replace(/\r/g, "").replace(/\n[ \t]/g, "").split("\n");
        let ev = null;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line === "BEGIN:VEVENT") {
                ev = {
                    start: null,
                    allDay: false,
                    title: "",
                    rule: null,
                    cancelled: false,
                    override: false
                };
            } else if (line === "END:VEVENT") {
                if (ev && ev.start && !ev.cancelled)
                    out.push(ev);
                ev = null;
            } else if (ev) {
                const c = line.indexOf(":");
                if (c < 0)
                    continue;
                const name = line.slice(0, c).split(";")[0].toUpperCase();
                const val = line.slice(c + 1);
                if (name === "DTSTART") {
                    const d = root.icsDate(val);
                    if (d) {
                        ev.start = d.date;
                        ev.allDay = d.allDay;
                    }
                } else if (name === "SUMMARY")
                    ev.title = val.replace(/\\n/gi, " ").replace(/\\([,;\\])/g, "$1");
                else if (name === "RRULE")
                    ev.rule = root.parseRule(val);
                else if (name === "STATUS" && val.toUpperCase() === "CANCELLED")
                    ev.cancelled = true;
            }
        }
        return out;
    }

    // Occurrences of ev inside [a, b): array of Dates.
    function occurrences(ev, a, b) {
        const out = [];
        const st = ev.start;
        if (!ev.rule) {
            if (st >= a && st < b)
                out.push(st);
            return out;
        }
        const r = ev.rule;
        const day0 = new Date(st.getFullYear(), st.getMonth(), st.getDate());
        const wd0 = (st.getDay() + 6) % 7;
        let n = 0;
        let guard = 0;
        for (let d = new Date(day0); d < b && guard < 8000; d.setDate(d.getDate() + 1), guard++) {
            const diff = Math.round((d - day0) / 86400000);
            let hit = false;
            if (r.freq === "DAILY")
                hit = diff % r.interval === 0;
            else if (r.freq === "WEEKLY") {
                const days = r.byday.length ? r.byday : [st.getDay()];
                hit = days.indexOf(d.getDay()) >= 0 && Math.floor((diff + wd0) / 7) % r.interval === 0;
            } else if (r.freq === "MONTHLY")
                hit = d.getDate() === st.getDate() && ((d.getFullYear() - st.getFullYear()) * 12 + d.getMonth() - st.getMonth()) % r.interval === 0;
            else if (r.freq === "YEARLY")
                hit = d.getDate() === st.getDate() && d.getMonth() === st.getMonth() && (d.getFullYear() - st.getFullYear()) % r.interval === 0;
            if (!hit)
                continue;
            const t = new Date(d.getFullYear(), d.getMonth(), d.getDate(), st.getHours(), st.getMinutes());
            if (t < st)
                continue;
            if (r.until && t > r.until)
                break;
            n++;
            if (r.count && n > r.count)
                break;
            if (t >= a && t < b)
                out.push(t);
        }
        return out;
    }

    // Events of the viewed month and the next 14 days, one entry per occurrence.
    readonly property var monthStart: new Date(viewYear, viewMonth, 1)
    readonly property var monthEnd: new Date(viewYear, viewMonth + 1, 1)

    property var khalEvents: []

    function expand(a, b) {
        const out = [];
        for (let i = 0; i < icsEvents.length; i++) {
            const ev = icsEvents[i];
            const occ = occurrences(ev, a, b);
            for (let j = 0; j < occ.length; j++)
                out.push({
                    when: occ[j],
                    allDay: ev.allDay,
                    title: ev.title
                });
        }
        for (let k = 0; k < khalEvents.length; k++)
            if (khalEvents[k].when >= a && khalEvents[k].when < b)
                out.push(khalEvents[k]);
        out.sort((x, y) => x.when - y.when);
        return out;
    }

    // Days of the viewed month that have events: { 22: true, ... }
    readonly property var busyDays: {
        const m = {};
        const list = expand(monthStart, monthEnd);
        for (let i = 0; i < list.length; i++)
            m[list[i].when.getDate()] = true;
        return m;
    }

    readonly property var upcoming: {
        const a = new Date(today.getFullYear(), today.getMonth(), today.getDate());
        const b = new Date(a.getFullYear(), a.getMonth(), a.getDate() + 14);
        return expand(a, b).slice(0, 3);
    }

    function pad2(n) {
        return n < 10 ? "0" + n : String(n);
    }

    function whenText(e) {
        const d = e.when;
        const sameDay = d.getFullYear() === today.getFullYear() && d.getMonth() === today.getMonth() && d.getDate() === today.getDate();
        const day = sameDay ? "Today" : weekdayShort[d.getDay()] + " " + d.getDate();
        return e.allDay ? day : day + " " + pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    // Fetch the ICS links (at most every 15 minutes; cached in ShellState).
    function loadFeeds() {
        if (ShellState.calendarFeeds.length === 0) {
            icsEvents = [];
            return;
        }
        if (ShellState.calendarRaw.length > 0 && Date.now() - ShellState.calendarAt < 900000) {
            applyRaw(ShellState.calendarRaw);
            return;
        }
        fetcher.command = ["sh", "-c", 'for u in "$@"; do curl -fsSL --max-time 20 --max-filesize 5000000 --proto "=https" --proto-redir "=https" "$u" 2>/dev/null; printf "\\n@@ZERE-FEED@@\\n"; done', "sh"].concat(ShellState.calendarFeeds);
        fetcher.running = false;
        fetcher.running = true;
    }

    function applyRaw(chunks) {
        let all = [];
        for (let i = 0; i < chunks.length; i++)
            all = all.concat(parseIcs(chunks[i]));
        icsEvents = all;
    }

    Process {
        id: fetcher
        stdout: StdioCollector {
            onStreamFinished: {
                const chunks = this.text.split("@@ZERE-FEED@@").filter(c => c.indexOf("BEGIN:VCALENDAR") >= 0);
                ShellState.calendarRaw = chunks;
                ShellState.calendarAt = Date.now();
                root.applyRaw(chunks);
            }
        }
    }

    Component.onCompleted: loadFeeds()

    // --- khal (optional): upcoming events and quick add ----------------------------
    property bool hasKhal: false
    property string addStatus: ""

    function quickAdd(text) {
        const t = text.trim();
        if (t === "")
            return;
        // Words go straight to khal (no shell): `khal new tomorrow 10:00 Dentist`
        adder.command = ["khal", "new"].concat(t.split(/\s+/));
        adder.running = false;
        adder.running = true;
        quickInput.text = "";
    }

    Process {
        id: adder
        onExited: (code, st) => {
            root.addStatus = code === 0 ? "Added" : "khal could not parse that";
            khal.running = false;
            khal.running = true;
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v khal"]
        stdout: StdioCollector {
            onStreamFinished: root.hasKhal = this.text.trim() !== ""
        }
    }

    Process {
        id: khal
        command: ["sh", "-c", "command -v khal >/dev/null 2>&1 && khal list --day-format '' --format '{start-date} {start-time} {title}' today 45d"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const lines = this.text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const m = /^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}) (.*)$/.exec(lines[i].trim());
                    const m2 = m ? null : /^(\d{4})-(\d{2})-(\d{2})\s+(.*)$/.exec(lines[i].trim());
                    if (m)
                        out.push({
                            when: new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]),
                            allDay: false,
                            title: m[6]
                        });
                    else if (m2)
                        out.push({
                            when: new Date(+m2[1], +m2[2] - 1, +m2[3]),
                            allDay: true,
                            title: m2[4]
                        });
                }
                root.khalEvents = out;
            }
        }
    }

    implicitWidth: 252
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 3

        // Month navigation
        Item {
            width: col.width
            height: 24

            Chip {
                anchors.left: parent.left
                width: 30
                height: 24
                label: "‹"
                onClicked: root.shiftMonth(-1)
            }

            Text {
                anchors.centerIn: parent
                text: root.monthNames[root.viewMonth] + " " + root.viewYear
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                font.bold: true
                color: Theme.fg

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.viewYear = root.today.getFullYear();
                        root.viewMonth = root.today.getMonth();
                    }
                }
            }

            Chip {
                anchors.right: parent.right
                width: 30
                height: 24
                label: "›"
                onClicked: root.shiftMonth(1)
            }
        }

        // Weekday header
        Row {
            Repeater {
                model: root.dayNames

                Text {
                    required property string modelData

                    width: col.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.fgVariant
                }
            }
        }

        // Day grid (6 weeks; the last row is dropped when empty)
        Grid {
            columns: 7

            Repeater {
                model: root.cells

                Item {
                    id: cell
                    required property int modelData
                    required property int index

                    readonly property bool isToday: modelData > 0 && root.viewingCurrentMonth && modelData === root.today.getDate()

                    width: col.width / 7
                    height: modelData === 0 && index >= 35 ? 0 : 20
                    visible: height > 0

                    Rectangle {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 9
                        visible: cell.isToday
                        color: Theme.primary
                    }

                    Text {
                        anchors.centerIn: parent
                        text: cell.modelData > 0 ? cell.modelData : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        font.bold: cell.isToday
                        color: cell.isToday ? Theme.primaryText : Theme.fg
                    }

                    // Event marker
                    Rectangle {
                        visible: cell.modelData > 0 && !!root.busyDays[cell.modelData]
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 0
                        width: 3
                        height: 3
                        radius: 1.5
                        color: cell.isToday ? Theme.primaryText : Theme.primary
                    }
                }
            }
        }

        // Upcoming events (hidden when there are none)
        Column {
            visible: root.upcoming.length > 0
            width: col.width
            spacing: 2

            Text {
                text: "Upcoming"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                font.bold: true
                color: Theme.fg
            }

            Repeater {
                model: root.upcoming

                Item {
                    required property var modelData
                    width: col.width
                    height: 16

                    Text {
                        id: whenLabel
                        width: 82
                        text: root.whenText(modelData)
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.fgVariant
                    }
                    Text {
                        anchors.left: whenLabel.right
                        anchors.right: parent.right
                        elide: Text.ElideRight
                        text: modelData.title
                        textFormat: Text.PlainText
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.fg
                    }
                }
            }
        }

        // Quick add: "tomorrow 10:00 Dentist" -> `khal new` (needs khal).
        Item {
            id: quick
            visible: root.hasKhal
            width: col.width
            height: 28

            Rectangle {
                anchors.left: parent.left
                anchors.right: addBtn.left
                anchors.rightMargin: Theme.spaceSm
                height: 28
                radius: Theme.radiusSmall
                color: Theme.surfaceVariant

                TextInput {
                    id: quickInput
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spaceSm
                    anchors.rightMargin: Theme.spaceSm
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fg
                    onAccepted: root.quickAdd(text)
                }
                Text {
                    anchors.fill: quickInput
                    verticalAlignment: Text.AlignVCenter
                    visible: quickInput.text === ""
                    text: root.addStatus !== "" ? root.addStatus : "New: tomorrow 10:00 Dentist"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgVariant
                }
            }
            Chip {
                id: addBtn
                anchors.right: parent.right
                height: 28
                label: "Add"
                onClicked: root.quickAdd(quickInput.text)
            }
        }
    }
}
