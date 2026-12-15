import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs

// Omarchy-style bar: flat, opaque, top, 26px.
// Left: workspaces 1-5 (inactive dimmed) | Center: clock | Right: tray, bell, bluetooth, wifi, audio, cpu
Scope {
    id: root

    readonly property int barH: 26
    readonly property int fs: 13

    property bool altClock: false
    property int cpu: 0
    property var cpuPrev: null
    property bool online: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool btOn: Bluetooth.defaultAdapter?.enabled ?? false
    readonly property bool btConnected: Bluetooth.devices.values.filter(d => d.connected).length > 0

    function tui(title: string, bin: string): void {
        Quickshell.execDetached(["kitty", "--class", "tui-" + bin, "--title", title, "-e", bin]);
    }

    function ipc(target: string, method: string): void {
        Quickshell.execDetached(["qs", "ipc", "call", target, method]);
    }

    PwObjectTracker { objects: [root.sink] }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ---- light polling (shared across all monitors) ----
    Process {
        id: cpuProc
        command: ["sh", "-c", "head -1 /proc/stat"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(/\s+/).slice(1).map(Number);
                if (p.length < 5) return;
                const idle = p[3] + p[4];
                const total = p.reduce((a, b) => a + b, 0);
                if (root.cpuPrev) {
                    const dt = total - root.cpuPrev.total;
                    const di = idle - root.cpuPrev.idle;
                    root.cpu = dt > 0 ? Math.round(100 * (1 - di / dt)) : 0;
                }
                root.cpuPrev = { idle: idle, total: total };
            }
        }
    }

    Process {
        id: netProc
        command: ["sh", "-c", "cat /sys/class/net/wl*/operstate /sys/class/net/en*/operstate 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: root.online = text.indexOf("up") >= 0
        }
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            cpuProc.running = true;
            netProc.running = true;
        }
    }

    // ---- one flat text segment ----
    component Seg: MouseArea {
        id: seg
        property alias text: lbl.text
        property real dim: 1
        property color tint: Theme.text
        height: 26
        implicitWidth: Math.max(12, lbl.implicitWidth) + 15
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        Text {
            id: lbl
            anchors.centerIn: parent
            color: seg.tint
            font.family: Theme.fontName
            font.pixelSize: root.fs
            opacity: seg.containsMouse ? 1 : seg.dim
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            anchors { top: true; left: true; right: true }
            implicitHeight: root.barH
            color: Theme.surface

            Item {
                anchors.fill: parent

                // ---------- left: workspaces ----------
                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    height: root.barH

                    Repeater {
                        model: 5
                        Seg {
                            required property int index
                            readonly property bool active: Hyprland.focusedWorkspace?.id === index + 1
                            text: String(index + 1)
                            dim: active ? 1 : 0.5
                            tint: active ? Theme.accent : Theme.text
                            onClicked: Hyprland.dispatch("workspace " + (index + 1))
                        }
                    }
                }

                // ---------- center: clock ----------
                Seg {
                    anchors.centerIn: parent
                    text: root.altClock
                        ? Qt.formatDateTime(clock.date, "d MMMM yyyy")
                        : Qt.formatDateTime(clock.date, "dddd HH:mm")
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) root.altClock = !root.altClock;
                        else root.ipc("calendar", "toggle");
                    }
                }

                // ---------- right: indicators ----------
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    height: root.barH

                    // tray
                    Repeater {
                        model: SystemTray.items
                        MouseArea {
                            id: trayBtn
                            required property var modelData
                            width: 26
                            height: root.barH
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.LeftButton) {
                                    modelData.activate();
                                } else if (modelData.hasMenu) {
                                    const p = trayBtn.mapToItem(win.contentItem, 0, root.barH);
                                    modelData.display(win, p.x, p.y);
                                } else {
                                    modelData.secondaryActivate();
                                }
                            }
                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: 16
                                source: trayBtn.modelData.icon
                            }
                        }
                    }

                    // notifications (left: center, right: do-not-disturb)
                    Seg {
                        text: "󰂚"
                        onClicked: mouse => root.ipc("notifications", mouse.button === Qt.RightButton ? "toggleDnd" : "toggle")
                    }

                    // tailscale (left: on/off, right: copy your tailnet IP)
                    Seg {
                        readonly property bool on: TailscaleState.connected
                        text: TailscaleState.busy ? "󰑓" : "󰖂"
                        dim: on ? 1 : 0.4
                        tint: on ? Theme.accent : (TailscaleState.state === "unavailable" ? Theme.red : Theme.text)
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) TailscaleState.copyIp();
                            else TailscaleState.toggle();
                        }
                    }

                    // bluetooth
                    Seg {
                        text: root.btConnected ? "󰂱" : (root.btOn ? "󰂯" : "󰂲")
                        dim: root.btOn ? 1 : 0.5
                        onClicked: root.tui("Bluetooth", "bluetui")
                    }

                    // network
                    Seg {
                        text: root.online ? "󰤨" : "󰤭"
                        dim: root.online ? 1 : 0.5
                        tint: root.online ? Theme.text : Theme.red
                        onClicked: root.tui("Wi-Fi", "impala")
                    }

                    // audio (scroll: volume, right-click: mute)
                    Seg {
                        readonly property var a: root.sink?.audio ?? null
                        text: (a && a.muted) ? "󰝟" : "󰕾"
                        tint: (a && a.muted) ? Theme.red : Theme.text
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) { if (a) a.muted = !a.muted; }
                            else root.tui("Audio", "wiremix");
                        }
                        onWheel: wheel => {
                            if (!a) return;
                            const d = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                            a.volume = Math.max(0, Math.min(1, a.volume + d));
                        }
                    }

                    // cpu
                    Seg {
                        text: "󰍛"
                        tint: root.cpu > 85 ? Theme.red : Theme.text
                        onClicked: root.tui("btop", "btop")
                    }
                }
            }
        }
    }
}
