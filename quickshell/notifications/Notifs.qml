pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification daemon + shared state. Replaces swaync/mako/dunst.
Singleton {
    id: root

    property bool dnd: false
    property bool centerOpen: false
    property var popups: []              // notifications currently shown as toasts
    property double lastClosed: 0

    readonly property int count: server.trackedNotifications.values.length
    readonly property var items: newestFirst()

    function newestFirst() {
        const v = server.trackedNotifications.values;
        const out = [];
        for (let i = v.length - 1; i >= 0; i--) out.push(v[i]);
        return out;
    }

    function hidePopup(n) {
        popups = popups.filter(p => p !== n);
    }

    function expirePopup(n) {
        hidePopup(n);
        if (n && n.transient) n.expire();
    }

    function openCenter() {
        if (centerOpen) return;
        if (Date.now() - lastClosed > 350) {
            // the cooldown stops the bar button re-opening it right after
            // an outside click has just closed it
            popups = [];
            centerOpen = true;
        }
    }

    function closeCenter() {
        centerOpen = false;
    }

    function toggleCenter() {
        if (centerOpen) closeCenter();
        else openCenter();
    }

    function toggleDnd() {
        dnd = !dnd;
        if (dnd) popups = [];
    }

    function clearAll() {
        const v = server.trackedNotifications.values;
        const all = [];
        for (let i = 0; i < v.length; i++) all.push(v[i]);
        all.forEach(n => n.dismiss());
        popups = [];
    }

    onCenterOpenChanged: if (!centerOpen) lastClosed = Date.now()

    IpcHandler {
        target: "notifications"
        function toggle(): void    { root.toggleCenter(); }
        function open(): void      { root.openCenter(); }
        function close(): void     { root.closeCenter(); }
        function clear(): void     { root.clearAll(); }
        function toggleDnd(): void { root.toggleDnd(); }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: false

        onNotification: n => {
            n.tracked = true;
            n.closed.connect(() => root.hidePopup(n));
            if (!root.dnd && !root.centerOpen)
                root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, 4);
        }
    }
}
