// Wallpaper picker (SUPER+SHIFT+W): a full-screen carousel of tall cards that
// bends along an arc (the middle one is the biggest). Left/Right, mouse wheel or
// a click move through them; Enter or a click on the middle card applies it.
// Reads the wallpaper folder (default ~/Pictures/Wallpapers): images, GIFs and
// videos. Picking one saves it and regenerates the theme palette with matugen
// (videos need mpvpaper, see install.sh --with-video-wallpaper).
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../common"
import "../theme"
import "../services"

Scope {
    id: root

    // Logical state (open) and window state (shown): the window stays up for
    // the closing animation.
    property bool open: false
    property bool shown: false
    // Screen the next pick applies to ("" = all screens).
    property string target: ""

    onOpenChanged: {
        if (open) {
            hideTimer.stop();
            shown = true;
        } else {
            hideTimer.restart();
        }
    }

    Timer {
        id: hideTimer
        interval: Theme.animMedium + 40
        onTriggered: root.shown = false
    }

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            root.open = !root.open;
        }
        function show(): void {
            root.open = true;
        }
        function hide(): void {
            root.open = false;
        }
    }

    Connections {
        target: ShellState

        function onWallpaperPickerRequested() {
            root.open = true;
        }
    }

    FolderListModel {
        id: folder
        folder: "file://" + ShellState.wallpaperDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP", "*.GIF", "*.MP4", "*.WEBM", "*.MKV", "*.MOV"]
        showDirs: false
        sortField: FolderListModel.Name
    }

    PanelWindow {
        id: win
        visible: root.shown
        screen: ShellState.focusedScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "zere-overlay"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut {
            sequence: "Escape"
            onActivated: root.open = false
        }

        // Dim a little and close on a click outside the cards.
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.open ? 0.45 : 0)
            Behavior on color {
                ColorAnimation { duration: Theme.animMedium }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.open = false
            }
        }

        Item {
            id: stage
            anchors.fill: parent
            opacity: root.open ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animMedium
                    easing.type: Easing.OutCubic
                }
            }

            // Which screen the next pick applies to.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.08
                spacing: Theme.spaceSm
                visible: Quickshell.screens.length > 1

                Chip {
                    label: "All screens"
                    active: root.target === ""
                    implicitHeight: 32
                    onClicked: root.target = ""
                }

                Repeater {
                    model: Quickshell.screens

                    Chip {
                        required property var modelData
                        label: modelData.name
                        active: root.target === modelData.name
                        implicitHeight: 32
                        onClicked: root.target = modelData.name
                    }
                }
            }

            function applyCurrent() {
                const i = carousel.currentIndex;
                if (i < 0 || i >= folder.count)
                    return;
                ShellState.setWallpaper(folder.get(i, "filePath"), root.target);
                // Enter (or a click on the middle card) applies it and closes the picker.
                root.open = false;
            }

            PathView {
                id: carousel
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 520
                model: folder
                focus: root.open
                pathItemCount: Math.min(11, Math.max(1, folder.count))
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                snapMode: PathView.SnapToItem
                highlightMoveDuration: 260
                clip: false

                Keys.onLeftPressed: decrementCurrentIndex()
                Keys.onRightPressed: incrementCurrentIndex()
                Keys.onReturnPressed: stage.applyCurrent()
                Keys.onEnterPressed: stage.applyCurrent()

                path: Path {
                    startX: -60
                    startY: carousel.height / 2 + 70
                    PathAttribute { name: "itemScale"; value: 0.52 }
                    PathAttribute { name: "itemZ"; value: 0 }
                    PathAttribute { name: "itemOpacity"; value: 0.55 }
                    PathCurve {
                        x: carousel.width / 2
                        y: carousel.height / 2 - 10
                    }
                    PathAttribute { name: "itemScale"; value: 1.0 }
                    PathAttribute { name: "itemZ"; value: 10 }
                    PathAttribute { name: "itemOpacity"; value: 1.0 }
                    PathCurve {
                        x: carousel.width + 60
                        y: carousel.height / 2 + 70
                    }
                    PathAttribute { name: "itemScale"; value: 0.52 }
                    PathAttribute { name: "itemZ"; value: 0 }
                    PathAttribute { name: "itemOpacity"; value: 0.55 }
                }

                delegate: Item {
                    id: card
                    required property int index
                    required property string filePath
                    required property string fileName
                    readonly property bool video: ShellState.isVideo(filePath)
                    readonly property bool current: PathView.isCurrentItem
                    readonly property bool active: (root.target === "" ? ShellState.wallpaper : ShellState.wallpaperFor(root.target)) === filePath

                    width: 200
                    height: 360
                    scale: PathView.itemScale
                    z: PathView.itemZ
                    opacity: PathView.itemOpacity

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusLarge
                        color: Theme.surfaceVariant
                        clip: true
                        border.width: card.current ? 3 : 1
                        border.color: card.active ? Theme.primary : Qt.alpha("#ffffff", card.current ? 0.8 : 0.35)

                        Column {
                            anchors.centerIn: parent
                            visible: card.video
                            spacing: Theme.spaceXs
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String.fromCodePoint(0xF040A)
                                font.family: Theme.fontFamily
                                font.pixelSize: 36
                                color: Theme.fgVariant
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 160
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle
                                text: card.fileName
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSmall
                                color: Theme.fgVariant
                            }
                        }

                        Image {
                            anchors.fill: parent
                            visible: !card.video
                            source: card.video ? "" : "file://" + card.filePath
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 400
                            sourceSize.height: 720
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card.current)
                                stage.applyCurrent();
                            else
                                carousel.currentIndex = card.index;
                        }
                    }
                }

                // Mouse wheel moves one card at a time.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        if (wheel.angleDelta.y + wheel.angleDelta.x > 0)
                            carousel.decrementCurrentIndex();
                        else
                            carousel.incrementCurrentIndex();
                    }
                }
            }

            // Name of the card in the middle and a hint.
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: carousel.bottom
                anchors.topMargin: Theme.spaceMd
                spacing: Theme.spaceXs
                visible: folder.count > 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: carousel.currentIndex >= 0 && carousel.currentIndex < folder.count ? folder.get(carousel.currentIndex, "fileName") : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    font.bold: true
                    color: "#ffffff"
                    style: Text.Outline
                    styleColor: Qt.alpha("#000000", 0.5)
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "← → or scroll · Enter or click applies · Esc closes"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Qt.alpha("#ffffff", 0.75)
                    style: Text.Outline
                    styleColor: Qt.alpha("#000000", 0.5)
                }
            }

            Text {
                anchors.centerIn: parent
                visible: folder.count === 0
                text: "No wallpapers in " + ShellState.wallpaperDir
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: "#ffffff"
            }
        }
    }
}
