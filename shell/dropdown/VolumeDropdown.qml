// Volume dropdown: master slider, mute button and the list of outputs, plus
// the microphone (default input slider, mute) and the list of inputs.
// Clicking an output or input makes it the preferred default.
import QtQuick
import Quickshell.Services.Pipewire
import "../common"
import "../theme"

Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: sink !== null && sink !== undefined && sink.audio !== null && sink.audio !== undefined
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property bool muted: hasAudio ? sink.audio.muted : false

    // Hardware outputs only (no application streams).
    readonly property var sinks: {
        const out = [];
        const nodes = Pipewire.nodes.values;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n.isSink && !n.isStream && n.audio)
                out.push(n);
        }
        return out;
    }

    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool hasMic: source !== null && source !== undefined && source.audio !== null && source.audio !== undefined
    readonly property real micVolume: hasMic ? source.audio.volume : 0
    readonly property bool micMuted: hasMic ? source.audio.muted : false

    // Hardware inputs only (no application streams, no output sinks).
    readonly property var sources: {
        const out = [];
        const nodes = Pipewire.nodes.values;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n.isSink && !n.isStream && n.audio)
                out.push(n);
        }
        return out;
    }

    // Application playback streams (programs, not hardware): they output
    // audio to a sink, so isSink is false.
    readonly property var apps: {
        const out = [];
        const nodes = Pipewire.nodes.values;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n.isStream && !n.isSink && n.audio)
                out.push(n);
        }
        return out;
    }

    function appName(node) {
        const props = node.properties;
        if (props && props["application.name"])
            return props["application.name"];
        if (node.nickname !== "")
            return node.nickname;
        return node.description !== "" ? node.description : node.name;
    }

    implicitWidth: 280
    implicitHeight: col.implicitHeight

    // `properties` of a node is only valid while it is tracked.
    PwObjectTracker {
        objects: root.sinks.concat(root.sources).concat(root.apps).concat([root.sink, root.source])
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.spaceMd

        Text {
            text: "Volume"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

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

        Text {
            text: "Output"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Repeater {
            model: root.sinks

            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool current: root.sink !== null && root.sink !== undefined && modelData.id === root.sink.id

                width: col.width
                height: 36
                radius: Theme.radiusMedium
                color: current ? Theme.selectFill : (area.containsMouse ? Theme.hover : "transparent")

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceMd
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: row.modelData.description !== "" ? row.modelData.description : row.modelData.name
                    textFormat: Text.PlainText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: row.current ? Theme.selectText : Theme.fg
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Pipewire.preferredDefaultAudioSink = row.modelData
                }
            }
        }

        Text {
            text: "Microphone"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Row {
            visible: root.hasMic
            spacing: Theme.spaceMd
            height: 40

            Chip {
                width: 48
                icon: root.micMuted ? String.fromCodePoint(0xF036D) : String.fromCodePoint(0xF036C)
                active: !root.micMuted
                onClicked: {
                    if (root.hasMic)
                        root.source.audio.muted = !root.source.audio.muted;
                }
            }

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: col.width - 48 - 48 - Theme.spaceMd * 2
                value: root.micVolume
                onMoved: v => {
                    if (root.hasMic)
                        root.source.audio.volume = v;
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 48
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.micVolume * 100) + "%"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontNormal
                color: Theme.fg
            }
        }

        Text {
            visible: !root.hasMic
            text: "No input device"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            color: Theme.fgVariant
        }

        Repeater {
            model: root.sources

            delegate: Rectangle {
                id: srcRow
                required property var modelData
                readonly property bool current: root.source !== null && root.source !== undefined && modelData.id === root.source.id

                width: col.width
                height: 36
                radius: Theme.radiusMedium
                color: current ? Theme.selectFill : (srcArea.containsMouse ? Theme.hover : "transparent")

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceMd
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: srcRow.modelData.description !== "" ? srcRow.modelData.description : srcRow.modelData.name
                    textFormat: Text.PlainText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    color: srcRow.current ? Theme.selectText : Theme.fg
                }

                MouseArea {
                    id: srcArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Pipewire.preferredDefaultAudioSource = srcRow.modelData
                }
            }
        }

        Text {
            visible: root.apps.length > 0
            text: "Applications"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontNormal
            font.bold: true
            color: Theme.fg
        }

        Repeater {
            model: root.apps

            delegate: Column {
                id: appRow
                required property var modelData

                width: col.width
                spacing: 2

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.appName(appRow.modelData)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }

                Row {
                    spacing: Theme.spaceMd
                    height: 36

                    Chip {
                        width: 44
                        height: 36
                        icon: appRow.modelData.audio.muted ? Theme.icons.volumeMuted : Theme.icons.volume
                        onClicked: appRow.modelData.audio.muted = !appRow.modelData.audio.muted
                    }

                    Slider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: col.width - 44 - 48 - Theme.spaceMd * 2
                        value: appRow.modelData.audio.volume
                        onMoved: v => appRow.modelData.audio.volume = v
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(appRow.modelData.audio.volume * 100) + "%"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fg
                    }
                }
            }
        }
    }
}
