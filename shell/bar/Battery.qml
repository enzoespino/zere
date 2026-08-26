// Battery indicator (Quickshell.Services.UPower). Loaded from a Loader in
// Bar.qml; `present` is false on desktops and VMs, so nothing is shown there.
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../theme"

Item {
    id: root

    readonly property var dev: UPower.displayDevice
    readonly property bool present: dev !== null && dev.isPresent && dev.isLaptopBattery
    readonly property int percent: dev ? Math.round(dev.percentage * 100) : 0
    readonly property bool charging: dev ? dev.state === UPowerDeviceState.Charging : false
    readonly property bool low: present && !charging && percent <= 15

    // Alerts: a warning at 15% and a critical one at 5% while discharging.
    property int _alertLevel: 100
    onPercentChanged: checkAlert()
    onChargingChanged: checkAlert()
    function checkAlert() {
        if (!present)
            return;
        if (charging) {
            _alertLevel = 100;
            return;
        }
        if (percent <= 5 && _alertLevel > 5) {
            _alertLevel = 5;
            Quickshell.execDetached(["notify-send", "-a", "Zere", "-u", "critical", "-i", "battery-caution", "Battery critical", percent + "% left: plug in the charger"]);
        } else if (percent <= 15 && _alertLevel > 15) {
            _alertLevel = 15;
            Quickshell.execDetached(["notify-send", "-a", "Zere", "-u", "normal", "-i", "battery-low", "Battery low", percent + "% left"]);
        }
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row
        spacing: Theme.spaceXs

        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.charging ? Theme.icons.batteryCharging : (root.low ? Theme.icons.batteryLow : Theme.icons.battery)
            font.pixelSize: Theme.barFontIcon
            color: root.low ? Theme.error : Theme.barText
        }

        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.percent + "%"
            color: root.low ? Theme.error : Theme.barText
        }
    }
}
