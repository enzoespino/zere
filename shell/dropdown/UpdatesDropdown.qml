// Updates dropdown: how many updates are pending (repo / AUR) and buttons to
// update everything, the system or Zere itself in a terminal.
//   Update all    -> `zere update`            (Zere, then the whole system)
//   Update system -> `zere upgrade`           (pacman -Syu, AUR, flatpak, with snapshot)
//   Update Zere   -> `zere update --system`   (pull the repo and reinstall the config only)
// The terminal comes from ZERE_TERMINAL (default ghostty).
import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../theme"
import "../services"

Item {
    id: root

    implicitWidth: 300
    implicitHeight: col.implicitHeight + Theme.spaceMd * 2

    property int repo: 0
    property int aur: 0
    property bool checking: false
    readonly property string terminal: Quickshell.env("ZERE_TERMINAL") || "ghostty"

    function check() {
        if (counter.running)
            return;
        checking = true;
        counter.running = true;
    }

    function run(args) {
        Quickshell.execDetached([root.terminal, "-e"].concat(args));
        ShellState.closeDropdown();
    }

    Component.onCompleted: check()

    Process {
        id: counter
        command: ["sh", "-c", "zere updates-count 2>/dev/null || ~/.local/bin/zere updates-count 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.match(/repo=(\d+)/);
                const a = text.match(/aur=(\d+)/);
                root.repo = r ? parseInt(r[1]) : 0;
                root.aur = a ? parseInt(a[1]) : 0;
            }
        }
        onExited: (code, status) => root.checking = false
    }

    Column {
        id: col
        x: Theme.spaceMd
        y: Theme.spaceMd
        width: parent.width - Theme.spaceMd * 2
        spacing: Theme.spaceSm

        Text {
            text: "Updates"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fgVariant
            text: root.checking ? "Checking…" : (root.repo + root.aur === 0 ? "Everything is up to date." : root.repo + " from the repositories, " + root.aur + " from the AUR")
        }

        Flow {
            width: parent.width
            spacing: Theme.spaceSm

            Chip {
                icon: String.fromCodePoint(0xF06B0)
                label: "Update all"
                active: root.repo + root.aur > 0
                onClicked: root.run([ShellState.zereBin, "update"])
            }

            Chip {
                icon: String.fromCodePoint(0xF06B0)
                label: "Update system"
                active: root.repo + root.aur > 0
                onClicked: root.run([ShellState.zereBin, "upgrade"])
            }

            Chip {
                icon: String.fromCodePoint(0xF0493)
                label: "Update Zere"
                onClicked: root.run([ShellState.zereBin, "update", "--system"])
            }

            Chip {
                label: "Check now"
                onClicked: root.check()
            }
        }
    }
}
