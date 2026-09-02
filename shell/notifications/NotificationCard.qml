// A single notification card. In `popup` mode it hides itself after a few
// seconds (critical ones don't); in the notification center it stays.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "../theme"
import "../common"

GlassSurface {
    id: root

    required property var notification
    property bool popup: false
    signal hidePopup

    readonly property bool critical: notification.urgency === NotificationUrgency.Critical

    implicitHeight: content.implicitHeight + Theme.spaceMd * 2
    border.color: critical ? Theme.error : Theme.barBorder

    Timer {
        interval: root.notification.expireTimeout > 0 ? root.notification.expireTimeout * 1000 : 6000
        running: root.popup && !root.critical && !hover.hovered
        onTriggered: root.hidePopup()
    }

    HoverHandler {
        id: hover
    }

    // Click on the card: dismiss. Placed before the content so that the
    // action buttons receive their own clicks.
    MouseArea {
        anchors.fill: parent
        onClicked: root.notification.dismiss()
    }

    Column {
        id: content
        x: Theme.spaceMd
        y: Theme.spaceMd
        width: parent.width - Theme.spaceMd * 2
        spacing: Theme.spaceSm

        Row {
            width: parent.width
            spacing: Theme.spaceMd

            IconImage {
                id: image
                width: 40
                height: 40
                source: /^(\/|file:|image:)/.test(root.notification.image) ? root.notification.image : Quickshell.iconPath(root.notification.appIcon, "dialog-information")
            }

            Column {
                width: parent.width - image.width - Theme.spaceMd
                spacing: 2

                Text {
                    width: parent.width
                    text: root.notification.appName
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }

                Text {
                    width: parent.width
                    text: root.notification.summary
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontNormal
                    font.bold: true
                    color: Theme.fg
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    // Only <b>, <i> and <u> survive: no images, links or size tags.
                    text: (root.notification.body || "").replace(/<(?!\/?(b|i|u)\s*>)[^>]*>/gi, "")
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSmall
                    color: Theme.fgVariant
                }
            }
        }

        Row {
            visible: root.notification.actions.length > 0
            spacing: Theme.spaceSm

            Repeater {
                model: root.notification.actions

                delegate: Rectangle {
                    id: action
                    required property var modelData

                    implicitWidth: label.implicitWidth + Theme.spaceLg * 2
                    implicitHeight: 32
                    radius: Theme.radiusMedium
                    color: actionArea.containsMouse ? Theme.hover : Theme.surfaceVariant

                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: action.modelData.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSmall
                        color: Theme.fg
                    }

                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: action.modelData.invoke()
                    }
                }
            }
        }
    }
}
