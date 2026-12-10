import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        readonly property int defaultTimeoutMs: 6000

        visible: (Quickshell.screens.length === 1 || Hyprland.focusedMonitor?.name === modelData.name)
                 && Notifs.popups.length > 0
                 && !Notifs.dnd
                 && !Notifs.centerOpen

        anchors { top: true; right: true }
        margins { top: 12; right: 12 }
        implicitWidth: 340
        implicitHeight: Math.max(1, stack.implicitHeight)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notification-popups"

        Column {
            id: stack
            width: parent.width
            spacing: 8

            Repeater {
                model: ScriptModel {
                    values: Notifs.popups
                    objectProp: "id"
                }

                delegate: NotificationItem {
                    id: toast
                    required property var modelData
                    notif: modelData
                    card: true
                    width: stack.width

                    // Auto-hide after expireTimeout (or 6s default). Critical notifications stay until clicked.
                    // Hovering a toast pauses its timer.
                    Timer {
                        interval: toast.notif && toast.notif.expireTimeout > 0
                                  ? toast.notif.expireTimeout
                                  : win.defaultTimeoutMs
                        running: toast.notif !== null
                                 && toast.notif.urgency !== NotificationUrgency.Critical
                                 && !hover.hovered
                        onTriggered: Notifs.expirePopup(toast.notif)
                    }
                    HoverHandler { id: hover }
                }
            }
        }
    }
}
