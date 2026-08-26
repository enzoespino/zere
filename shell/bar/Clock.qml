// Date and time. Wrapped by a BarItem that opens the calendar dropdown.
import QtQuick
import Quickshell
import "../theme"

BarText {
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
    font.family: Theme.fontDisplay
}
