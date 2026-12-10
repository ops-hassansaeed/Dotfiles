import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import qs
import qs.notifications
import qs.calendar

Scope {
    id: root

    // ───────────── Helpers ─────────────
    function tui(title, cmd) {
        Quickshell.execDetached([Theme.terminal, "--class", "tui-" + cmd, "--title", title, "-e", cmd]);
    }

    // ───────────── Wi-Fi state (impala uses iwd, so read the kernel directly) ─────────────
    property bool wifiUp: false
    Process {
        id: wifiProc
        command: ["sh", "-c", "cat /sys/class/net/wl*/operstate 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: root.wifiUp = (text.trim() === "up")
        }
    }
    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: wifiProc.running = true
    }

    // ───────────── Audio ─────────────
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [root.sink] }

    function audioIcon() {
        if (!sink || !sink.audio || sink.audio.muted) return "󰝟";
        const v = sink.audio.volume;
        return v < 0.34 ? "󰕿" : (v < 0.67 ? "󰖀" : "󰕾");
    }
    function changeVolume(delta) {
        if (!sink || !sink.audio) return;
        sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + delta));
    }

    // ───────────── Bluetooth ─────────────
    function btIcon() {
        const a = Bluetooth.defaultAdapter;
        if (!a || !a.enabled) return "󰂲";
        const devs = Bluetooth.devices.values;
        for (let i = 0; i < devs.length; i++)
            if (devs[i].connected) return "󰂱";
        return "󰂰";
    }

    // ───────────── Clock ─────────────
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
    property bool clockAlt: false

    // ───────────── Reusable module button ─────────────
    component BarButton: MouseArea {
        id: btn
        property string glyph: ""
        property color fg: Theme.text
        property color hoverFg: Theme.hover
        signal leftClicked()
        signal rightClicked()
        signal scrolledUp()
        signal scrolledDown()

        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        implicitWidth: lbl.implicitWidth + 18
        implicitHeight: lbl.implicitHeight + 4

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) rightClicked();
            else leftClicked();
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) scrolledUp();
            else if (wheel.angleDelta.y < 0) scrolledDown();
        }

        Text {
            id: lbl
            anchors.centerIn: parent
            text: btn.glyph
            textFormat: Text.PlainText
            color: btn.containsMouse ? btn.hoverFg : btn.fg
            font.family: Theme.fontName
            font.pixelSize: Theme.fontSize
            font.bold: true
        }
    }

    // ───────────── The bar (one per monitor) ─────────────
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors { bottom: true; left: true; right: true }
            implicitHeight: Theme.barHeight
            color: Theme.bar

            // LEFT: workspaces
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: 5

                    delegate: Rectangle {
                        id: ws
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property bool active: Hyprland.focusedWorkspace?.id === wsId

                        width: wsText.implicitWidth + 14
                        height: wsText.implicitHeight + 4
                        radius: 2
                        color: active ? Theme.accent : "transparent"

                        Text {
                            id: wsText
                            anchors.centerIn: parent
                            text: ws.wsId
                            color: ws.active ? Theme.accentText
                                 : (wsMouse.containsMouse ? Theme.hover : Theme.inactive)
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            font.underline: ws.active
                        }

                        MouseArea {
                            id: wsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("workspace " + ws.wsId)
                            onWheel: wheel => {
                                Hyprland.dispatch(wheel.angleDelta.y > 0 ? "workspace -1" : "workspace +1");
                            }
                        }
                    }
                }
            }

            // CENTER: clock (click to toggle long format)
            BarButton {
                anchors.centerIn: parent
                fg: Theme.clock
                glyph: Qt.formatDateTime(clock.date,
                root.clockAlt ? "dddd, MMMM d, yyyy (hh:mm:ss AP)" : "hh:mm AP")
                onLeftClicked: CalendarState.toggle()
                onRightClicked: root.clockAlt = !root.clockAlt
            }

            // RIGHT: bluetooth, wifi, audio, notifications
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                BarButton {
                    fg: Theme.bt
                    glyph: root.btIcon()
                    onLeftClicked: root.tui("󰂯  Bluetooth", "bluetui")
                    onRightClicked: root.tui("󰂯  Bluetooth", "bluetui")
                }

                BarButton {
                    fg: Theme.wifi
                    glyph: root.wifiUp ? "󰤨" : "󰤭"
                    onLeftClicked: root.tui("󰤨  Wi-Fi", "impala")
                    onRightClicked: root.tui("󰤨  Wi-Fi", "impala")
                }

                BarButton {
                    fg: Theme.audio
                    glyph: root.audioIcon()
                    onLeftClicked: root.tui("󰕾  Audio", "wiremix")
                    onRightClicked: {
                        if (root.sink && root.sink.audio)
                            root.sink.audio.muted = !root.sink.audio.muted;
                    }
                    onScrolledUp: root.changeVolume(0.05)
                    onScrolledDown: root.changeVolume(-0.05)
                }

                BarButton {
                    fg: Notifs.count > 0 ? Theme.red : Theme.text
                    glyph: Notifs.dnd ? "󰂛" : "󰂚"
                    onLeftClicked: Notifs.toggleCenter()
                    onRightClicked: Notifs.toggleDnd()
                }
            }
        }
    }
}
