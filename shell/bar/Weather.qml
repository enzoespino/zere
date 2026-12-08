// Weather (temperature + condition) from wttr.in, refreshed every 30 minutes.
// Location comes from ZERE_WEATHER_LOCATION (empty = detected by IP).
// Invisible when there is no network or the service fails.
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Item {
    id: root

    property string temp: ""
    property string condition: ""
    // Sunrise / sunset in minutes since midnight (from wttr.in); -1 = unknown.
    property int sunrise: -1
    property int sunset: -1

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    // After sunset (or before sunrise) a clear sky is shown as a moon.
    readonly property bool night: {
        const m = clock.date.getHours() * 60 + clock.date.getMinutes();
        if (sunrise >= 0 && sunset >= 0)
            return m < sunrise || m >= sunset;
        return m < 7 * 60 || m >= 20 * 60;
    }
    readonly property bool available: temp !== ""

    visible: available
    // Only the icon at rest; the temperature slides in on hover.
    readonly property bool hovered: area.containsMouse
    // Same 32 px cell as the toggles on the other side of the clock (ExtraSlot): 28 + 4.
    implicitWidth: available ? Math.max(28, content.implicitWidth) + Theme.spaceXs : 0
    implicitHeight: 28
    // Minimal hover: slightly dimmed at rest, fully opaque under the pointer.
    opacity: area.containsMouse ? 1.0 : 0.75
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animFast
        }
    }

    readonly property string location: Quickshell.env("ZERE_WEATHER_LOCATION") || ""

    function glyph(c) {
        const s = c.toLowerCase();
        if (s.indexOf("thunder") !== -1)
            return String.fromCodePoint(0xF0593);
        if (s.indexOf("snow") !== -1 || s.indexOf("sleet") !== -1 || s.indexOf("blizzard") !== -1)
            return String.fromCodePoint(0xF0598);
        if (s.indexOf("rain") !== -1 || s.indexOf("drizzle") !== -1 || s.indexOf("shower") !== -1)
            return String.fromCodePoint(0xF0597);
        if (s.indexOf("fog") !== -1 || s.indexOf("mist") !== -1)
            return String.fromCodePoint(0xF0591);
        if (s.indexOf("partly") !== -1)
            return String.fromCodePoint(night ? 0xF0F31 : 0xF0595);   // night: cloud + moon
        if (s.indexOf("cloud") !== -1 || s.indexOf("overcast") !== -1)
            return String.fromCodePoint(0xF0590);
        return String.fromCodePoint(night ? 0xF0594 : 0xF0599);       // moon / sun
    }

    Process {
        id: fetch
        command: ["curl", "-fsS", "--max-time", "8", "https://wttr.in/" + encodeURIComponent(root.location) + "?format=%t+%C+%S+%s"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                // Valid answers look like "+12°C Partly cloudy".
                // Now with sunrise and sunset: "+12°C Partly cloudy 07:12:34 18:05:11".
                const m = t.match(/^([+-]?\d+\S*)\s+(.+?)\s+(\d{2}):(\d{2}):\d{2}\s+(\d{2}):(\d{2}):\d{2}$/);
                if (m) {
                    root.temp = m[1];
                    root.condition = m[2];
                    root.sunrise = +m[3] * 60 + +m[4];
                    root.sunset = +m[5] * 60 + +m[6];
                } else {
                    const m2 = t.match(/^([+-]?\d+\S*)\s+(.+)$/);
                    if (m2) {
                        root.temp = m2[1];
                        root.condition = m2[2];
                    }
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0) {
                root.temp = "";
                root.condition = "";
            }
        }
    }

    Timer {
        interval: 30 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fetch.running)
                fetch.running = true;
        }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: root.hovered ? Theme.spaceXs : 0

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.glyph(root.condition)
            font.family: Theme.fontFamily
            font.weight: Theme.barWeight
            font.pixelSize: Theme.barFontIcon
            color: Theme.barText
            style: Text.Outline
            styleColor: Theme.barTextOutline
        }

        Text {
            id: tempText
            anchors.verticalCenter: parent.verticalCenter
            width: root.hovered ? implicitWidth : 0
            clip: true
            opacity: root.hovered ? 1.0 : 0.0
            Behavior on width {
                NumberAnimation {
                    duration: Theme.animMedium
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animFast
                }
            }
            text: root.temp
            font.family: Theme.fontFamily
            font.weight: Theme.barWeight
            font.pixelSize: Theme.barFontNormal
            color: Theme.barText
            style: Text.Outline
            styleColor: Theme.barTextOutline
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            if (!fetch.running)
                fetch.running = true;
        }
    }
}
