// Network dropdown: interface status and Bluetooth. Sections are loaded
// separately to isolate module failures.
import QtQuick
import "../theme"

Item {
    id: root

    implicitWidth: 300
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: Theme.spaceMd

        Loader {
            width: col.width
            height: item ? item.implicitHeight : 0
            source: "../control/NetworkSection.qml"
        }

        Loader {
            width: col.width
            height: item ? item.implicitHeight : 0
            source: "../control/BluetoothSection.qml"
        }
    }
}
