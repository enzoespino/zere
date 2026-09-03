// Bluetooth: adapter switch, scanning and device list.
// Click a device: connect or disconnect (or pair if it is new).
import QtQuick
import Quickshell.Bluetooth
import "../common"
import "../theme"

Item {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool enabledNow: adapter ? adapter.enabled : false

    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: Theme.spaceSm

        Text {
            text: "Bluetooth"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Row {
            spacing: Theme.spaceSm

            Chip {
                icon: root.enabledNow ? Theme.icons.bluetooth : Theme.icons.bluetoothOff
                label: root.adapter ? (root.enabledNow ? "On" : "Off") : "Unavailable"
                active: root.enabledNow
                onClicked: {
                    if (root.adapter)
                        root.adapter.enabled = !root.adapter.enabled;
                }
            }

            Chip {
                visible: root.enabledNow
                label: root.adapter && root.adapter.discovering ? "Scanning…" : "Scan"
                active: root.adapter ? root.adapter.discovering : false
                onClicked: {
                    if (root.adapter)
                        root.adapter.discovering = !root.adapter.discovering;
                }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: 150
            visible: root.enabledNow
            clip: true
            spacing: 2
            model: root.adapter ? root.adapter.devices : null

            delegate: Rectangle {
                id: device
                required property var modelData

                width: list.width
                height: 40
                radius: Theme.radiusMedium
                color: area.containsMouse ? Theme.hover : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceSm
                    anchors.right: stateLabel.left
                    anchors.rightMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: device.modelData.name
                    textFormat: Text.PlainText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Theme.fg
                }

                Text {
                    id: stateLabel
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    text: device.modelData.connected ? "connected" + (device.modelData.battery > 0 ? "  " + Math.round(device.modelData.battery * 100) + "%" : "") : (device.modelData.paired ? "paired" : "new")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: device.modelData.connected ? Theme.primary : Theme.fgVariant
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (device.modelData.connected)
                            device.modelData.disconnect();
                        else if (device.modelData.paired)
                            device.modelData.connect();
                        else
                            device.modelData.pair();
                    }
                }
            }
        }
    }
}
