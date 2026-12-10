import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import qs

// Prayer reminder: set a time per prayer, an alarm plays when it arrives.
// IPC target: "prayer"  ->  toggle / open / close / stop / snooze / test
Scope {
    id: root

    // ---- UI state ----
    property bool open: false
    property double lastClosed: 0

    // ---- alarm state ----
    property bool ringing: false
    property string ringingName: ""
    property string lastFired: ""
    property double snoozeAt: 0
    property string snoozeName: ""

    // ---- settings (edit freely) ----
    property int snoozeMinutes: 5
    property int maxRingSeconds: 120
    // Any file your player can read. For an adhan mp3, put it somewhere and
    // switch soundCmd to mpv (see below)
    property string soundFile: Quickshell.shellPath("prayer/adhan.mp3")
    property var soundCmd: ["mpv", "--no-video", "--no-terminal", "--really-quiet", soundFile]
    // property var soundCmd: ["mpv", "--no-video", "--really-quiet", soundFile]

    property var prayers: [
        { name: "Fajr",    time: "05:00", enabled: true },
        { name: "Dhuhr",   time: "12:30", enabled: true },
        { name: "Asr",     time: "16:00", enabled: true },
        { name: "Maghrib", time: "18:30", enabled: true },
        { name: "Isha",    time: "20:00", enabled: true }
    ]

    readonly property string storePath: Quickshell.env("HOME") + "/.local/state/quickshell-prayer.json"

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
        onDateChanged: root.tick()
    }

    // ---- persistence ----
    FileView {
        id: store
        path: root.storePath
        onLoaded: {
            try {
                var j = JSON.parse(store.text());
                if (j.prayers) root.prayers = j.prayers;
            } catch (e) {
                console.log("prayer: bad state file, using defaults");
            }
        }
        onLoadFailed: {}   // first run: no file yet, keep defaults
    }

    function save() {
        store.setText(JSON.stringify({ prayers: root.prayers }, null, 2));
    }

    function setTime(i, t) {
        var p = root.prayers.slice();
        p[i] = { name: p[i].name, time: t, enabled: p[i].enabled };
        root.prayers = p;
        save();
    }

    function setEnabled(i, v) {
        var p = root.prayers.slice();
        p[i] = { name: p[i].name, time: p[i].time, enabled: v };
        root.prayers = p;
        save();
    }

    // ---- 12h display helpers (times are stored as 24h "HH:mm") ----
    function meridiem(t) { return parseInt(t.split(":")[0]) >= 12 ? "PM" : "AM"; }
    function fmt12(t) {
        var h = parseInt(t.split(":")[0]) % 12;
        if (h === 0) h = 12;
        return (h < 10 ? "0" : "") + h + ":" + t.split(":")[1];
    }
    function to24(text, ap) {
        var parts = text.split(":");
        var h = parseInt(parts[0]) % 12;
        if (ap === "PM") h += 12;
        return (h < 10 ? "0" : "") + h + ":" + parts[1];
    }

    // ---- scheduling ----
    function tick() {
        var d = clock.date;
        var hm = Qt.formatTime(d, "HH:mm");
        var day = Qt.formatDate(d, "yyyy-MM-dd");

        for (var i = 0; i < root.prayers.length; i++) {
            var p = root.prayers[i];
            var key = day + " " + p.name + " " + p.time;
            if (p.enabled && p.time === hm && root.lastFired !== key) {
                root.lastFired = key;
                ring(p.name);
            }
        }

        if (root.snoozeAt > 0 && Date.now() >= root.snoozeAt) {
            var n = root.snoozeName;
            root.snoozeAt = 0;
            ring(n);
        }
    }

    function computeNext() {
        var now = clock.date;
        var best = null;
        var bestDiff = 1e18;
        for (var i = 0; i < root.prayers.length; i++) {
            var p = root.prayers[i];
            if (!p.enabled) continue;
            var parts = p.time.split(":");
            var t = new Date(now.getFullYear(), now.getMonth(), now.getDate(),
                             parseInt(parts[0]), parseInt(parts[1]), 0);
            if (t <= now) t.setDate(t.getDate() + 1);
            var diff = t - now;
            if (diff < bestDiff) { bestDiff = diff; best = p; }
        }
        if (!best) return "No prayers enabled";
        var mins = Math.floor(bestDiff / 60000);
        var h = Math.floor(mins / 60);
        var m = mins % 60;
        return "Next: " + best.name + " in " + (h > 0 ? h + "h " : "") + m + "m";
    }
    property string nextText: computeNext()

    // ---- alarm ----
    function ring(name) {
        root.ringingName = name;
        root.ringing = true;
        sound.running = true;
        stopTimer.restart();
        Quickshell.execDetached(["notify-send", "-u", "critical", name + " time", "It's time for " + name]);
    }

    function stop() {
        root.ringing = false;
        stopTimer.stop();
        sound.running = false;
    }

    function snooze() {
        root.snoozeName = root.ringingName;
        root.snoozeAt = Date.now() + root.snoozeMinutes * 60000;
        stop();
    }

    function toggle() {
        if (open) {
            open = false;
        } else if (Date.now() - lastClosed > 350) {
            open = true;
        }
    }

    onOpenChanged: {
        if (!open) lastClosed = Date.now();
    }

    // Plays the sound once; restarts itself while ringing so it loops.
    Process {
        id: sound
        command: root.soundCmd
        onExited: (exitCode, exitStatus) => {
            if (root.ringing && exitCode === 0) sound.running = true;
        }
    }

    Timer {
        id: stopTimer
        interval: root.maxRingSeconds * 1000
        onTriggered: root.stop()
    }

    IpcHandler {
        target: "prayer"
        function toggle(): void { root.toggle(); }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
        function stop(): void   { root.stop(); }
        function snooze(): void { root.snooze(); }
        function test(): void   { root.ring("Test"); }
    }

    // ---- small reusable button ----
    component PBtn: Rectangle {
        id: btn
        property string label: ""
        property color bg: Theme.overlay
        property color fg: Theme.text
        signal clicked()

        implicitHeight: 34
        radius: 8
        color: ma.containsMouse ? Theme.hover : bg

        Text {
            anchors.centerIn: parent
            text: btn.label
            color: ma.containsMouse ? Theme.accentText : btn.fg
            font.family: Theme.fontName
            font.pixelSize: Theme.fontSize
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            onClicked: btn.clicked()
        }
    }

    // ---- window ----
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            visible: Hyprland.focusedMonitor?.name === modelData.name
                     && (root.open || root.ringing)
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            anchors { top: true }
            margins { top: 48 }
            implicitWidth: 340
            implicitHeight: card.implicitHeight

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.open
                ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            HyprlandFocusGrab {
                windows: [win]
                active: win.visible && root.open && !root.ringing
                onCleared: root.open = false
            }

            Rectangle {
                id: card
                width: parent.width
                implicitHeight: col.implicitHeight + 32
                radius: 14
                color: Theme.surface
                border.color: root.ringing ? Theme.accent : Theme.overlay
                border.width: root.ringing ? 2 : 1

                ColumnLayout {
                    id: col
                    anchors { fill: parent; margins: 16 }
                    spacing: 12

                    // --- ringing block ---
                    ColumnLayout {
                        visible: root.ringing
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰂚"
                            color: Theme.accent
                            font.family: Theme.fontName
                            font.pixelSize: 40
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.ringingName + " time"
                            color: Theme.text
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize + 5
                            font.bold: true
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            PBtn {
                                Layout.fillWidth: true
                                label: "Stop"
                                bg: Theme.accent
                                fg: Theme.accentText
                                onClicked: root.stop()
                            }
                            PBtn {
                                Layout.fillWidth: true
                                label: "Snooze " + root.snoozeMinutes + "m"
                                onClicked: root.snooze()
                            }
                        }
                    }

                    // --- settings block ---
                    ColumnLayout {
                        visible: root.open
                        Layout.fillWidth: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Prayer times"
                                color: Theme.text
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontSize + 2
                                font.bold: true
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "×"
                                color: closeMa.containsMouse ? Theme.hover : Theme.muted
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontSize + 6
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.open = false
                                }
                            }
                        }

                        Text {
                            text: root.nextText
                            color: Theme.muted
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 2
                        }

                        Repeater {
                            model: root.prayers

                            delegate: RowLayout {
                                id: row
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle {
                                    width: 22; height: 22; radius: 6
                                    color: row.modelData.enabled ? Theme.accent : "transparent"
                                    border.color: Theme.overlay
                                    border.width: 2
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.setEnabled(row.index, !row.modelData.enabled)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: row.modelData.name
                                    color: row.modelData.enabled ? Theme.text : Theme.muted
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontSize
                                }

                                Rectangle {
                                    width: 68; height: 30; radius: 6
                                    color: Theme.overlay
                                    border.color: timeInput.activeFocus ? Theme.accent : "transparent"
                                    border.width: 1

                                    TextInput {
                                        id: timeInput
                                        anchors.centerIn: parent
                                        text: root.fmt12(row.modelData.time)
                                        inputMask: "99:99"
                                        color: Theme.text
                                        selectionColor: Theme.accent
                                        selectedTextColor: Theme.accentText
                                        font.family: Theme.fontName
                                        font.pixelSize: Theme.fontSize
                                        onEditingFinished: {
                                            if (/^(0[1-9]|1[0-2]):[0-5]\d$/.test(text))
                                                root.setTime(row.index,
                                                    root.to24(text, root.meridiem(row.modelData.time)));
                                            else
                                                text = root.fmt12(row.modelData.time);
                                        }
                                    }
                                }

                                // AM / PM toggle
                                Rectangle {
                                    width: 44; height: 30; radius: 6
                                    color: ampmMa.containsMouse ? Theme.hover : Theme.overlay

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.meridiem(row.modelData.time)
                                        color: ampmMa.containsMouse ? Theme.accentText : Theme.text
                                        font.family: Theme.fontName
                                        font.pixelSize: Theme.fontSize - 2
                                    }
                                    MouseArea {
                                        id: ampmMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            var ap = root.meridiem(row.modelData.time) === "AM" ? "PM" : "AM";
                                            root.setTime(row.index,
                                                root.to24(root.fmt12(row.modelData.time), ap));
                                        }
                                    }
                                }
                            }
                        }

                        PBtn {
                            Layout.fillWidth: true
                            label: "Test alarm"
                            onClicked: root.ring("Test")
                        }
                    }
                }
            }
        }
    }
}
