// Wallpaper picker (SUPER+SHIFT+W): a full-screen carousel of 16:9 cards that bends along
// an arc (the middle one is the biggest), over a live preview of the wallpaper it would apply.
// Left/Right, mouse wheel or a click move through them; Enter or a click on the middle card
// applies it; Home/End jump, R picks a random one to look at; the current wallpaper is marked.
// Reads the wallpaper folder (default ~/Pictures/Wallpapers): images, GIFs and videos.
// Cards use small cached thumbnails (bin/zere-thumbs, made at start and on every open), so
// opening is instant; the preview loads the real picture only after you rest on a card.
// Picking one saves it and regenerates the theme palette with matugen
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
            if (!thumbs.running)
                thumbs.running = true;
            focusCurrent();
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

    // Thumbnails: made once at start (so the first open is instant) and again on every open (a no-op when
    // nothing changed, ~0.1 s). When it finishes the cards reload their picture.
    property bool thumbsReady: false
    Process {
        id: thumbs
        command: ["sh", "-c", "PATH=\"$HOME/.local/bin:$PATH\"; if command -v zere-thumbs >/dev/null 2>&1; then exec zere-thumbs; fi; d=$(dirname \"$(readlink -f \"$HOME/.local/bin/zere\")\"); exec \"$d/zere-thumbs\""]
        running: true
        onExited: {
            root.thumbsReady = false;
            Qt.callLater(() => root.thumbsReady = true);
        }
    }

    // Put the carousel on the wallpaper that is applied now (for the chosen screen).
    function focusCurrent() {
        const cur = target === "" ? ShellState.wallpaper : ShellState.wallpaperFor(target);
        for (let i = 0; i < folder.count; i++) {
            if (folder.get(i, "filePath") === cur) {
                carousel.positionViewAtIndex(i, PathView.Center);
                carousel.currentIndex = i;
                return;
            }
        }
    }
    onTargetChanged: if (open) focusCurrent()

    FolderListModel {
        id: folder
        folder: "file://" + ShellState.wallpaperDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP", "*.GIF", "*.MP4", "*.WEBM", "*.MKV", "*.MOV"]
        showDirs: false
        sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready && root.open)
            root.focusCurrent()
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

        // File of the card in the middle ("" when the folder is empty) and its kind.
        readonly property string currentPath: carousel.currentIndex >= 0 && carousel.currentIndex < folder.count ? folder.get(carousel.currentIndex, "filePath") : ""
        readonly property bool currentIsVideo: currentPath !== "" && ShellState.isVideo(currentPath)

        // Backdrop: what the wallpaper would look like. The cached thumbnail shows at once; after you rest on
        // a card the real picture fades in over it (videos keep the thumbnail).
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.open ? 0.35 : 0)
            Behavior on color {
                ColorAnimation { duration: Theme.animMedium }
            }
            opacity: 1

            Image {
                anchors.fill: parent
                opacity: root.open ? 0.9 : 0
                source: root.thumbsReady && win.currentPath !== "" ? ShellState.thumbFor(win.currentPath) : ""
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: true
                Behavior on opacity {
                    NumberAnimation { duration: Theme.animMedium }
                }
            }

            Image {
                id: preview
                anchors.fill: parent
                // `wanted` is what the card in the middle needs; `loaded` is what has finished loading (compared as
                // plain strings: file names with spaces are percent-encoded in `source`).
                property string wanted: ""
                property string loaded: ""
                source: wanted
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize.width: win.width
                onStatusChanged: if (status === Image.Ready)
                    loaded = wanted
                opacity: root.open && wanted !== "" && loaded === wanted ? 0.95 : 0
                Behavior on opacity {
                    NumberAnimation { duration: 220 }
                }
            }

            // Darken the bottom so the labels stay readable on any picture.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * 0.45
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.alpha("#000000", 0.7) }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.open = false
            }
        }

        Timer {
            id: previewTimer
            interval: 220
            onTriggered: preview.wanted = win.currentPath !== "" && !win.currentIsVideo ? "file://" + win.currentPath : ""
        }
        Connections {
            target: carousel
            function onCurrentIndexChanged() {
                preview.wanted = "";
                previewTimer.restart();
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

            // Top row: which screen the next pick applies to (several monitors), and the folder button.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.07
                spacing: Theme.spaceSm

                Chip {
                    visible: Quickshell.screens.length > 1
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

                Chip {
                    label: "Open folder"
                    implicitHeight: 32
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", ShellState.wallpaperDir]);
                        root.open = false;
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
                anchors.verticalCenterOffset: parent.height * 0.06
                height: 400
                model: folder
                focus: root.open
                pathItemCount: Math.min(7, Math.max(1, folder.count))
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                snapMode: PathView.SnapToItem
                highlightMoveDuration: 240
                clip: false

                Keys.onLeftPressed: decrementCurrentIndex()
                Keys.onRightPressed: incrementCurrentIndex()
                Keys.onReturnPressed: stage.applyCurrent()
                Keys.onEnterPressed: stage.applyCurrent()
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Home) {
                        currentIndex = 0;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_End) {
                        currentIndex = Math.max(0, folder.count - 1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_R && folder.count > 1) {
                        // Look at a random one (Enter applies it).
                        let n = currentIndex;
                        while (n === currentIndex)
                            n = Math.floor(Math.random() * folder.count);
                        currentIndex = n;
                        event.accepted = true;
                    }
                }

                path: Path {
                    startX: -90
                    startY: carousel.height / 2 + 60
                    PathAttribute { name: "itemScale"; value: 0.5 }
                    PathAttribute { name: "itemZ"; value: 0 }
                    PathAttribute { name: "itemOpacity"; value: 0.5 }
                    PathCurve {
                        x: carousel.width / 2
                        y: carousel.height / 2 - 8
                    }
                    PathAttribute { name: "itemScale"; value: 1.0 }
                    PathAttribute { name: "itemZ"; value: 10 }
                    PathAttribute { name: "itemOpacity"; value: 1.0 }
                    PathCurve {
                        x: carousel.width + 90
                        y: carousel.height / 2 + 60
                    }
                    PathAttribute { name: "itemScale"; value: 0.5 }
                    PathAttribute { name: "itemZ"; value: 0 }
                    PathAttribute { name: "itemOpacity"; value: 0.5 }
                }

                delegate: Item {
                    id: card
                    required property int index
                    required property string filePath
                    required property string fileName
                    readonly property bool video: ShellState.isVideo(filePath)
                    readonly property bool current: PathView.isCurrentItem
                    readonly property bool applied: (root.target === "" ? ShellState.wallpaper : ShellState.wallpaperFor(root.target)) === filePath

                    // 16:9 cards, like the screens they are for.
                    width: 440
                    height: 248
                    scale: PathView.itemScale
                    z: PathView.itemZ
                    opacity: PathView.itemOpacity

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusLarge
                        color: Theme.surfaceVariant
                        clip: true
                        border.width: card.current ? 3 : 1
                        border.color: card.applied ? Theme.primary : Qt.alpha("#ffffff", card.current ? 0.85 : 0.3)

                        Image {
                            anchors.fill: parent
                            source: root.thumbsReady ? ShellState.thumbFor(card.filePath) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 480
                            sourceSize.height: 270
                            // No thumbnail yet (first run, or a video without ffmpeg): show the name instead.
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - Theme.spaceLg * 2
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            visible: !root.thumbsReady
                            text: card.fileName
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSmall
                            color: Theme.fgVariant
                        }

                        // Applied now.
                        Rectangle {
                            visible: card.applied
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: Theme.spaceSm
                            width: 26
                            height: 26
                            radius: 13
                            color: Theme.primary
                            Text {
                                anchors.centerIn: parent
                                text: String.fromCodePoint(0xF012C)
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                color: Theme.primaryText
                            }
                        }

                        // Video / GIF marker.
                        Rectangle {
                            visible: card.video
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: Theme.spaceSm
                            width: 26
                            height: 26
                            radius: 13
                            color: Qt.alpha("#000000", 0.55)
                            Text {
                                anchors.centerIn: parent
                                text: String.fromCodePoint(0xF040A)
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                color: "#ffffff"
                            }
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

            // Name and position of the card in the middle, and the keys.
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: carousel.bottom
                anchors.topMargin: Theme.spaceSm
                spacing: Theme.spaceXs
                visible: folder.count > 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: win.currentPath !== "" ? folder.get(carousel.currentIndex, "fileName").replace(/\.[^.]+$/, "") : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontLarge
                    font.bold: true
                    color: "#ffffff"
                    style: Text.Outline
                    styleColor: Qt.alpha("#000000", 0.5)
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (carousel.currentIndex + 1) + " / " + folder.count
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: Qt.alpha("#ffffff", 0.85)
                    style: Text.Outline
                    styleColor: Qt.alpha("#000000", 0.5)
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "← → or scroll · Enter or click applies · R random · Esc closes"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Qt.alpha("#ffffff", 0.7)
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
