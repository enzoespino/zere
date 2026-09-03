// Status of the network interfaces (read-only).
import QtQuick
import Quickshell.Networking
import "../theme"

Item {
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: Theme.spaceXs

        Text {
            text: "Network"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Repeater {
            model: Networking.devices

            delegate: Text {
                required property var modelData

                width: col.width
                elide: Text.ElideRight
                text: modelData.name + "  ·  " + (modelData.connected ? "connected" : "disconnected")
                textFormat: Text.PlainText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSmall
                color: modelData.connected ? Theme.fg : Theme.fgVariant
            }
        }
    }
}
