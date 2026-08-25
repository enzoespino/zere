pragma Singleton

// The one notification server of the session, shared by the popups
// (notifications/Notifications.qml) and the dropdown's notification center.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    readonly property alias server: server
    readonly property var list: server.trackedNotifications

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: notification => {
            notification.tracked = true;
            // Keep at most 25: a flooding app cannot grow the popup column forever.
            const items = server.trackedNotifications.values;
            for (let i = 0; i < items.length - 25; i++)
                items[i].dismiss();
        }
    }

    function clearAll() {
        const items = server.trackedNotifications.values;
        for (let i = items.length - 1; i >= 0; i--)
            items[i].dismiss();
    }
}
