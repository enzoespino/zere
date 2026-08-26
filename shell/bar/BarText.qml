// Text for the transparent bar: color follows the wallpaper luminance and a
// thin outline keeps it readable over busy images.
import QtQuick
import "../theme"

Text {
    font.family: Theme.fontFamily
    font.weight: Theme.barWeight
    font.pixelSize: Theme.barFontNormal
    color: Theme.barText
    style: Text.Outline
    styleColor: Theme.barTextOutline
}
