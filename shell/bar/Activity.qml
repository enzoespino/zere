// Activity entry of the bar: just the chip icon (no numbers). It turns yellow
// or red when a temperature crosses the thresholds (Settings > Activity).
// The details open in the Activity dropdown.
import QtQuick
import "../theme"
import "../services"

BarText {
    text: String.fromCodePoint(0xF035B)   // memory chip
    font.pixelSize: Theme.barFontIcon
    color: SystemStats.level === 2 ? Theme.error : (SystemStats.level === 1 ? "#f9a825" : Theme.barText)
}
