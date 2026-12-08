// Floating bar. Style "transparent": no background, it reads as a strip over the
// wallpaper and the text color adapts to the image (see Theme.barText).
// Style "notch": three dark rounded islands (left, center, right) hanging from the
// top edge, with light text. Chosen in Settings > Bar.
//   left:   workspaces + Spotify mini controller
//   center: [active extras] clock (calendar) [weather, updates, next event].
//           The extras (do not disturb, caffeine, night light, recording) hug
//           the clock only while they are on; hovering the clock also shows
//           the inactive ones, dimmed, so they can be switched on.
//   right:  tray, activity, vpn, tailscale, bitwarden, brightness, network
//           (laptops only), volume, battery
// Optional plugins are loaded through Loaders: a missing or broken one
// never takes the rest of the bar down.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: panel

    readonly property bool notch: ShellState.barStyle === "notch"
    readonly property real padX: Theme.spaceMd

    // "Top" layer: SUPER+F ("maximized") keeps the bar visible; real fullscreen (SUPER+SHIFT+F, games)
    // is drawn above this layer on purpose, so it hides the bar and gets the full frame rate.
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "zere-bar"

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: Theme.barMarginTop
        left: Theme.barMarginSide
        right: Theme.barMarginSide
    }
    implicitHeight: Theme.barHeight
    color: "transparent"

    Item {
        anchors.fill: parent

        Island {
            shown: panel.notch
            x: workspaces.x - panel.padX
            width: workspaces.width + 2 * panel.padX
        }

        Island {
            shown: panel.notch
            x: rightRow.x - panel.padX
            width: rightRow.width + 2 * panel.padX
        }

        // --- Left -------------------------------------------------------

        Workspaces {
            id: workspaces
            anchors.left: parent.left
            anchors.leftMargin: panel.notch ? panel.padX : 0
            anchors.verticalCenter: parent.verticalCenter
            screen: panel.screen
        }

        // Spotify mini controller: between the workspaces and the date,
        // only while there is a track (Settings > Bar "media" hides it).
        MiniPlayer {
            anchors.left: workspaces.right
            anchors.leftMargin: Theme.spaceLg
            anchors.verticalCenter: parent.verticalCenter
            enabled: ShellState.showMedia
            visible: ShellState.showMedia && present
        }

        // --- Center -----------------------------------------------------
        // [extras] clock [weather, media]
        // The whole group is ONE hover area. Active extras sit right next to
        // the clock (no gaps); inactive ones only appear, dimmed, while the
        // pointer is over the group. The clock stays centered.

        Item {
            id: centerGroup
            anchors.centerIn: parent
            width: clockItem.width + 2 * Math.max(extras.width, rightExtras.width, 100) + Theme.spaceMd * 2
            height: parent.height

            HoverHandler {
                id: centerHover
            }

            Island {
                shown: panel.notch
                readonly property real leftEdge: Math.min(extras.x, clockItem.x)
                readonly property real rightEdge: rightExtras.width > 0 ? Math.max(rightExtras.x + rightExtras.width, clockItem.x + clockItem.width) : clockItem.x + clockItem.width
                x: leftEdge - panel.padX
                width: rightEdge - leftEdge + 2 * panel.padX
            }

            Row {
                id: extras
                anchors.right: clockItem.left
                anchors.rightMargin: Theme.spaceXs
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                ExtraSlot {
                    anchors.verticalCenter: parent.verticalCenter
                    active: ShellState.dnd
                    reveal: centerHover.hovered

                    Loader {
                        source: "DndToggle.qml"
                    }
                }

                ExtraSlot {
                    anchors.verticalCenter: parent.verticalCenter
                    active: ShellState.caffeine
                    reveal: centerHover.hovered

                    Loader {
                        source: "Caffeine.qml"
                    }
                }

                // Night light (shown while the tint is on).
                ExtraSlot {
                    anchors.verticalCenter: parent.verticalCenter
                    active: ShellState.nightOn
                    reveal: centerHover.hovered

                    Loader {
                        id: nightLoader
                        source: "NightLight.qml"
                    }
                }

                // Screen recording: takes space only while recording (it
                // cannot be started from here, so it is never revealed).
                ExtraSlot {
                    anchors.verticalCenter: parent.verticalCenter
                    reserve: false
                    active: recordingLoader.item !== null && recordingLoader.item.active
                    reveal: false

                    Loader {
                        id: recordingLoader
                        source: "Recording.qml"
                    }
                }
            }

            BarItem {
                id: clockItem
                anchors.centerIn: parent
                dropdown: "calendar"

                Clock {}
            }

            Row {
                id: rightExtras
                anchors.left: clockItem.right
                // Mirror of `extras` on the left: same 32 px cells side by side (no extra spacing), and a
                // little more margin to the clock because the left cells carry their 4 px of padding inside.
                anchors.leftMargin: Theme.spaceXs + 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                // Weather: icon only, the temperature shows on hover.
                Loader {
                    anchors.verticalCenter: parent.verticalCenter
                    id: weatherLoader
                    active: ShellState.showWeather
                    visible: active && item !== null && item.available
                    source: "Weather.qml"
                }

                // Pending updates: next to the weather (or right after the
                // date when the weather is off). Only visible when there are
                // updates; the click opens the updates dropdown.
                BarItem {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: updatesLoader.item !== null && updatesLoader.item.total > 0
                    dropdown: "updates"

                    Loader {
                        id: updatesLoader
                        source: "Updates.qml"
                    }
                }

                // Next calendar event (needs khal; see docs/CALENDAR.md).
                Loader {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "NextEvent.qml"
                }
            }
        }

        // --- Right ------------------------------------------------------

        Row {
            id: rightRow
            anchors.right: parent.right
            anchors.rightMargin: panel.notch ? panel.padX : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceXs

            Tray {
                anchors.verticalCenter: parent.verticalCenter
                window: panel
            }

            // Activity (CPU, temperatures): opens the Activity dropdown.
            BarItem {
                anchors.verticalCenter: parent.verticalCenter
                visible: ShellState.showActivity
                dropdown: "activity"

                Loader {
                    source: "Activity.qml"
                }
            }

            Loader {
                anchors.verticalCenter: parent.verticalCenter
                source: "Vpn.qml"
            }

            Loader {
                anchors.verticalCenter: parent.verticalCenter
                active: ShellState.showTailscale
                source: "Tailscale.qml"
            }

            Loader {
                anchors.verticalCenter: parent.verticalCenter
                active: ShellState.showBitwarden
                source: "Bitwarden.qml"
            }

            Loader {
                anchors.verticalCenter: parent.verticalCenter
                source: "Brightness.qml"
            }

            // Laptops only: on desktops the network lives in Settings > Network.
            BarItem {
                anchors.verticalCenter: parent.verticalCenter
                visible: ShellState.isLaptop
                dropdown: "network"

                Loader {
                    source: "NetworkIndicator.qml"
                }
            }

            BarItem {
                anchors.verticalCenter: parent.verticalCenter
                dropdown: "volume"

                onMiddleClicked: volume.toggleMute()
                onWheelScrolled: wheel => volume.adjust(wheel.angleDelta.y)

                Volume {
                    id: volume
                }
            }

            // Only visible when a laptop battery exists.
            BarItem {
                id: batteryItem
                anchors.verticalCenter: parent.verticalCenter
                visible: batteryLoader.item !== null && batteryLoader.item.present

                Loader {
                    id: batteryLoader
                    source: "Battery.qml"
                }
            }
        }
    }
}
