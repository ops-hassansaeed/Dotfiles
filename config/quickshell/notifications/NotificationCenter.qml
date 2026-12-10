import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: panel
        required property var modelData
        screen: modelData

        visible: Notifs.centerOpen
                 && (Quickshell.screens.length === 1 || Hyprland.focusedMonitor?.name === modelData.name)

        anchors { bottom: true; right: true }
        margins { bottom: Theme.barHeight + 8; right: 8 }
        implicitWidth: 360
        implicitHeight: Math.min(480, 52 + Math.max(list.contentHeight, 64))
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notification-center"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        // Click anywhere else to close
        HyprlandFocusGrab {
            windows: [panel]
            active: panel.visible
            onCleared: Notifs.centerOpen = false
        }

        // Small inline text button
        component TextButton: Text {
            id: tb
            signal clicked()
            property color base: Theme.muted
            color: area.containsMouse ? Theme.hover : base
            font.family: Theme.fontName
            font.pixelSize: Theme.fontSize - 2
            font.bold: true
            MouseArea {
                id: area
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tb.clicked()
            }
        }

        onVisibleChanged: if (visible) focusScope.forceActiveFocus()

        FocusScope {
            id: focusScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Notifs.centerOpen = false

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: Theme.surface
                border.width: 1
                border.color: Theme.overlay
            }

            // Header
            Item {
                id: header
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 44

                Text {
                    anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                    text: "Notifications"
                    color: Theme.text
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }

                Row {
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 16

                    TextButton {
                        text: Notifs.dnd ? "DND on" : "DND"
                        base: Notifs.dnd ? Theme.accent : Theme.muted
                        onClicked: Notifs.toggleDnd()
                    }
                    TextButton {
                        text: "Clear"
                        visible: Notifs.count > 0
                        onClicked: Notifs.clearAll()
                    }
                }

                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1
                    color: Theme.overlay
                }
            }

            // List
            ListView {
                id: list
                anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom
                          bottomMargin: 6 }
                clip: true
                model: ScriptModel {
                    values: Notifs.items
                    objectProp: "id"
                }
                boundsBehavior: Flickable.StopAtBounds

                delegate: NotificationItem {
                    required property var modelData
                    notif: modelData
                    inCenter: true
                    width: list.width
                }
            }

            // Empty state
            Text {
                visible: Notifs.count === 0
                anchors { horizontalCenter: parent.horizontalCenter; top: header.bottom; topMargin: 20 }
                text: "No notifications"
                color: Theme.muted
                font.family: Theme.fontName
                font.pixelSize: Theme.fontSize - 2
            }
        }
    }
}
