// Control panel content (shown inside the bar's dropdown): theme mode, do not
// disturb, wallpapers, settings, volume and, on laptops only, power profile,
// network and Bluetooth (on desktops those live in Settings). Network and
// Bluetooth are loaded separately to isolate module failures.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../common"
import "../theme"
import "../services"

Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink !== undefined && sink.audio !== null && sink.audio !== undefined
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property bool muted: hasAudio ? sink.audio.muted : false

    implicitWidth: 380
    implicitHeight: col.implicitHeight

    PwObjectTracker {
        objects: [root.sink]
    }

    // Laptop-only extras (network, Bluetooth, power profiles).
    readonly property bool laptop: ShellState.isLaptop === true

    // Power profile (power-profiles-daemon). Hidden without powerprofilesctl.
    property bool hasPower: false
    property string powerProfile: ""

    Process {
        id: powerCheck
        command: ["sh", "-c", "command -v powerprofilesctl"]
        running: true
        onExited: (code, status) => {
            root.hasPower = code === 0;
            if (root.hasPower)
                powerGet.running = true;
        }
    }

    Process {
        id: powerGet
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: root.powerProfile = text.trim()
        }
    }

    Process {
        id: powerSet
        property string profile: "balanced"
        command: ["powerprofilesctl", "set", profile]
        onExited: (code, status) => {
            powerGet.running = false;
            powerGet.running = true;
        }
    }

    function setPower(p) {
        powerSet.profile = p;
        powerSet.running = false;
        powerSet.running = true;
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.spaceMd

        Text {
            text: "Control panel"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLarge
            font.bold: true
            color: Theme.fg
        }

        // Material (five); the gray palette is fixed, the accent follows the wallpaper.
        Flow {
            width: col.width
            spacing: Theme.spaceSm

            Chip {
                label: "Frosted light"
                active: ShellState.style === "frostedLight"
                onClicked: ShellState.setStyle("frostedLight")
            }
            Chip {
                label: "Glass"
                active: ShellState.style === "glass"
                onClicked: ShellState.setStyle("glass")
            }
            Chip {
                label: "Frosted deep"
                active: ShellState.style === "frostedDeep"
                onClicked: ShellState.setStyle("frostedDeep")
            }
            Chip {
                label: "Paper light"
                active: ShellState.style === "paperLight"
                onClicked: ShellState.setStyle("paperLight")
            }
            Chip {
                label: "Paper"
                active: ShellState.style === "paper"
                onClicked: ShellState.setStyle("paper")
            }
        }

        Grid {
            columns: 2
            spacing: Theme.spaceSm

            Chip {
                width: (col.width - Theme.spaceSm) / 2
                icon: ShellState.dnd ? Theme.icons.bellOff : Theme.icons.bell
                label: "Notifications off"
                active: ShellState.dnd
                onClicked: ShellState.setDnd(!ShellState.dnd)
            }

            Chip {
                width: (col.width - Theme.spaceSm) / 2
                icon: String.fromCodePoint(0xF186)
                label: "Night light"
                active: ShellState.nightOn
                onClicked: ShellState.nightToggle()
            }

            Chip {
                width: (col.width - Theme.spaceSm) / 2
                icon: String.fromCodePoint(0xF0F4)
                label: "Keep awake"
                active: ShellState.caffeine
                onClicked: ShellState.caffeine = !ShellState.caffeine
            }

            Chip {
                width: (col.width - Theme.spaceSm) / 2
                icon: Theme.icons.image
                label: "Wallpapers"
                onClicked: {
                    ShellState.closeDropdown();
                    ShellState.wallpaperPickerRequested();
                }
            }

            Chip {
                width: (col.width - Theme.spaceSm) / 2
                icon: Theme.icons.theme
                label: "Settings"
                onClicked: {
                    ShellState.closeDropdown();
                    ShellState.settingsRequested();
                }
            }
        }

        // Volume
        Row {
            spacing: Theme.spaceMd
            height: 40

            Chip {
                width: 48
                icon: root.muted ? Theme.icons.volumeMuted : Theme.icons.volume
                onClicked: {
                    if (root.hasAudio)
                        root.sink.audio.muted = !root.sink.audio.muted;
                }
            }

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: col.width - 48 - 48 - Theme.spaceMd * 2
                value: root.volume
                onMoved: v => {
                    if (root.hasAudio)
                        root.sink.audio.volume = v;
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 48
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.volume * 100) + "%"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fg
            }
        }

        // Power profile
        Row {
            visible: root.laptop && root.hasPower
            spacing: Theme.spaceSm

            Chip {
                width: (col.width - Theme.spaceSm * 2) / 3
                label: "Power saver"
                active: root.powerProfile === "power-saver"
                onClicked: root.setPower("power-saver")
            }
            Chip {
                width: (col.width - Theme.spaceSm * 2) / 3
                label: "Balanced"
                active: root.powerProfile === "balanced"
                onClicked: root.setPower("balanced")
            }
            Chip {
                width: (col.width - Theme.spaceSm * 2) / 3
                label: "Performance"
                active: root.powerProfile === "performance"
                onClicked: root.setPower("performance")
            }
        }

        Loader {
            width: col.width
            active: root.laptop
            visible: root.laptop
            height: item ? item.implicitHeight : 0
            source: "NetworkSection.qml"
        }

        Loader {
            width: col.width
            active: root.laptop
            visible: root.laptop
            height: item ? item.implicitHeight : 0
            source: "BluetoothSection.qml"
        }
    }
}
