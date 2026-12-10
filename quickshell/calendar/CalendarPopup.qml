import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

// Month calendar that pops up above the bar, centred (under your clock).
Scope {
    id: root

    property int firstDay: 1    // first column: 0 = Sunday, 1 = Monday

    readonly property var dayNames: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // qs ipc call calendar toggle
    IpcHandler {
        target: "calendar"
        function toggle(): void { CalendarState.toggle(); }
        function open(): void   { CalendarState.open = true; }
        function close(): void  { CalendarState.open = false; }
    }

    // Small text button (arrows)
    component NavButton: Text {
        id: nb
        signal clicked()
        color: navArea.containsMouse ? Theme.hover : Theme.muted
        font.family: Theme.fontName
        font.pixelSize: Theme.fontSize + 4
        font.bold: true
        MouseArea {
            id: navArea
            anchors.fill: parent
            anchors.margins: -8
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nb.clicked()
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            visible: CalendarState.open && Hyprland.focusedMonitor?.name === modelData.name

            // anchored to the bottom only => centred horizontally, right above the bar
            anchors { bottom: true }
            margins { bottom: Theme.barHeight + 8 }
            implicitWidth: card.width
            implicitHeight: card.height
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-calendar"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            HyprlandFocusGrab {
                windows: [win]
                active: win.visible
                onCleared: CalendarState.open = false
            }

            onVisibleChanged: if (visible) focusScope.forceActiveFocus()

            FocusScope {
                id: focusScope
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) CalendarState.open = false;
                    else if (event.key === Qt.Key_Left || event.key === Qt.Key_PageUp) CalendarState.shift(-1);
                    else if (event.key === Qt.Key_Right || event.key === Qt.Key_PageDown) CalendarState.shift(1);
                    else if (event.key === Qt.Key_Up) CalendarState.shift(-12);
                    else if (event.key === Qt.Key_Down) CalendarState.shift(12);
                    else if (event.key === Qt.Key_T || event.key === Qt.Key_Home) CalendarState.goToday();
                    else return;
                    event.accepted = true;
                }

                Rectangle {
                    id: card
                    width: 7 * 36 + 6 * 2 + 32
                    height: content.implicitHeight + 32
                    radius: 8
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.overlay

                    MouseArea {
                        anchors.fill: parent
                        onPressed: focusScope.forceActiveFocus()
                        onWheel: wheel => CalendarState.shift(wheel.angleDelta.y > 0 ? -1 : 1)
                    }

                    Column {
                        id: content
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 8

                        // ───── Header: ‹  Month Year  › ─────
                        Item {
                            width: parent.width
                            height: 32

                            NavButton {
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: "‹"
                                onClicked: CalendarState.shift(-1)
                            }

                            Text {
                                anchors.centerIn: parent
                                text: Qt.formatDate(new Date(CalendarState.viewYear, CalendarState.viewMonth, 1), "MMMM yyyy")
                                color: titleArea.containsMouse ? Theme.hover : Theme.text
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontSize
                                font.bold: true

                                MouseArea {
                                    id: titleArea
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: CalendarState.goToday()   // jump back to this month
                                }
                            }

                            NavButton {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: "›"
                                onClicked: CalendarState.shift(1)
                            }
                        }

                        // ───── Weekday names ─────
                        Grid {
                            columns: 7
                            spacing: 2
                            Repeater {
                                model: 7
                                delegate: Text {
                                    required property int index
                                    width: 36
                                    horizontalAlignment: Text.AlignHCenter
                                    text: root.dayNames[(root.firstDay + index) % 7]
                                    color: Theme.muted
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontSize - 3
                                    font.bold: true
                                }
                            }
                        }

                        // ───── 6 x 7 day grid ─────
                        Grid {
                            columns: 7
                            spacing: 2

                            Repeater {
                                model: 42

                                delegate: Rectangle {
                                    id: cell
                                    required property int index

                                    // first visible day of the grid
                                    readonly property int offset: (new Date(CalendarState.viewYear, CalendarState.viewMonth, 1).getDay()
                                                                   - root.firstDay + 7) % 7
                                    readonly property date day: new Date(CalendarState.viewYear, CalendarState.viewMonth,
                                                                         1 - offset + index)
                                    readonly property bool inMonth: day.getMonth() === CalendarState.viewMonth
                                    readonly property bool isToday: day.getFullYear() === clock.date.getFullYear()
                                                                    && day.getMonth() === clock.date.getMonth()
                                                                    && day.getDate() === clock.date.getDate()

                                    width: 36
                                    height: 32
                                    radius: 6
                                    color: isToday ? Theme.accent
                                         : (cellArea.containsMouse ? Theme.overlay : "transparent")

                                    Text {
                                        anchors.centerIn: parent
                                        text: cell.day.getDate()
                                        color: cell.isToday ? Theme.accentText
                                             : cell.inMonth ? Theme.text : Theme.muted
                                        font.family: Theme.fontName
                                        font.pixelSize: Theme.fontSize - 2
                                        font.bold: cell.isToday
                                    }

                                    MouseArea {
                                        id: cellArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
