// Wallpaper picker (SUPER+SHIFT+W): a full-screen carousel of 16:9 cards that bends along
// an arc (the middle one is the biggest), over the blurred, dimmed desktop.
// Left/Right, mouse wheel or a click move through them; Enter or a click on the middle card
// applies it; Home/End jump, R picks a random one to look at; the current wallpaper is marked.
// A pick applies to every monitor. Keys 1, 2, 3... aim the next pick at one monitor; the same key again
// goes back to all of them. Each card has a thin border and a name in that picture's own accent color.
// Reads the wallpaper folder (default ~/Pictures/Wallpapers): images, GIFs and videos.
// Cards use small cached thumbnails (bin/zere-thumbs, made at start and on every open), so
// opening is instant. The wallpaper changes only when you pick one.
// Picking one saves it and regenerates the theme palette with matugen
// (videos need mpvpaper: the "Video and GIF wallpapers" app of the installer).
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../common"
import "../theme"
import "../services"

Scope {
    id: root

    // Logical state (open) and window state (shown): the window stays up for
    // the closing animation.
    property bool open: false
    property bool shown: false
    // Screen the next pick applies to ("" = all screens). Keys 1..9 set it, the same key clears it.
    property string target: ""

    // Accent color of each picture (md5 of its path -> "#rrggbb"), written by bin/zere-thumbs.
    property var accents: ({})
    function accentFor(path) {
        return accents[Qt.md5(path)] || Theme.primary;
    }
    function parseAccents(text) {
        const m = {};
        for (const line of text.split("\n")) {
            const f = line.split("\t");
            if (f.length === 2 && /^#[0-9a-fA-F]{6}$/.test(f[1]))
                m[f[0]] = f[1];
        }
        accents = m;
    }
    FileView {
        id: accentFile
        path: ShellState.thumbDir + "/accents.tsv"
        printErrors: false
        onLoaded: root.parseAccents(text())
    }
    // "Aim the next pick at monitor n" (n starts at 1); the same monitor again means all of them.
    function aimAt(n) {
        const sc = Quickshell.screens;
        if (n < 1 || n > sc.length)
            return;
        const name = sc[n - 1].name;
        target = target === name ? "" : name;
    }
    function targetNumber() {
        const sc = Quickshell.screens;
        for (let i = 0; i < sc.length; i++)
            if (sc[i].name === target)
                return i + 1;
        return 0;
    }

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
            accentFile.reload();
            Qt.callLater(() => root.thumbsReady = true);
        }
    }

    // "crimson-blade.jpg" -> "Crimson blade".
    function prettyName(path) {
        if (path === "")
            return "";
        const base = path.substring(path.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ").trim();
        return base.charAt(0).toUpperCase() + base.slice(1);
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

        // Backdrop: the desktop stays where it is, dimmed and blurred (the "zere-overlay" layer rule
        // blurs whatever is behind it). The wallpaper only changes when you pick one.
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.open ? 0.45 : 0)
            Behavior on color {
                ColorAnimation { duration: Theme.animMedium }
            }

            // Darken the bottom so the labels stay readable on any picture.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * 0.4
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.alpha("#000000", 0.35) }
                }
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

            // Only when one monitor is aimed at: a small tag with its number and name.
            Rectangle {
                visible: root.target !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.08
                width: tagText.implicitWidth + Theme.spaceLg * 2
                height: 30
                radius: height / 2
                color: Qt.alpha("#000000", 0.4)
                border.width: 1
                border.color: Qt.alpha(root.accentFor(win.currentPath), 0.8)
                Text {
                    id: tagText
                    anchors.centerIn: parent
                    text: root.targetNumber() + "  ·  " + root.target
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: root.accentFor(win.currentPath)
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
                    } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && event.modifiers === Qt.NoModifier) {
                        root.aimAt(event.key - Qt.Key_0);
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
                    readonly property color accent: root.accentFor(filePath)
                    readonly property bool applied: (root.target === "" ? ShellState.wallpaper : ShellState.wallpaperFor(root.target)) === filePath

                    // 16:9 cards, like the screens they are for.
                    width: 440
                    height: 248
                    scale: PathView.itemScale
                    z: PathView.itemZ
                    opacity: PathView.itemOpacity

                    // The picture, cut to the rounded shape. (Rectangle { clip: true } ignores the radius,
                    // so the corners stayed square and the image covered the border.)
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Theme.radiusLarge
                        color: Theme.surfaceVariant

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
                    }

                    // A thin frame in the picture's own accent color, drawn above the picture.
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusLarge
                        color: "transparent"
                        border.width: card.current ? 2 : 1
                        border.color: Qt.alpha(card.accent, card.current ? 1.0 : 0.55)
                    }

                    // Applied now: a small dot in the accent color.
                    Rectangle {
                        visible: card.applied
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: Theme.spaceMd
                        width: 10
                        height: 10
                        radius: 5
                        color: card.accent
                    }

                    // Video / GIF marker: just the glyph.
                    Text {
                        visible: card.video
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: Theme.spaceMd
                        text: String.fromCodePoint(0xF040A)
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: "#ffffff"
                        style: Text.Outline
                        styleColor: Qt.alpha("#000000", 0.6)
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

            // Just the name of the card in the middle, in that picture's accent color.
            Text {
                id: nameText
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: carousel.bottom
                anchors.topMargin: Theme.spaceMd
                visible: folder.count > 0
                text: root.prettyName(win.currentPath)
                font.family: "Inter"
                font.pixelSize: 30
                font.weight: Font.Medium
                font.letterSpacing: 1.5
                color: root.accentFor(win.currentPath)
                style: Text.Outline
                styleColor: Qt.alpha("#000000", 0.35)
                Behavior on color {
                    ColorAnimation { duration: Theme.animMedium }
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
