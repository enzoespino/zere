// Network status: wired, wifi or disconnected (Quickshell.Networking).
// Loaded from a Loader in Bar.qml to isolate module failures.
import QtQuick
import Quickshell.Networking
import "../theme"

Item {
    id: root

    function currentKind() {
        const devices = Networking.devices.values;
        let wifi = false;
        let wired = false;
        for (let i = 0; i < devices.length; i++) {
            const d = devices[i];
            if (!d.connected)
                continue;
            if (d.type === DeviceType.Wifi)
                wifi = true;
            else if (d.type === DeviceType.Wired)
                wired = true;
        }
        return wired ? "wired" : (wifi ? "wifi" : "none");
    }

    readonly property string kind: currentKind()

    implicitWidth: glyph.implicitWidth
    implicitHeight: glyph.implicitHeight

    BarText {
        id: glyph
        text: root.kind === "wired" ? Theme.icons.ethernet
            : root.kind === "wifi" ? Theme.icons.wifi
            : Theme.icons.wifiOff
        font.pixelSize: Theme.barFontIcon
        opacity: root.kind === "none" ? 0.6 : 1
    }
}
