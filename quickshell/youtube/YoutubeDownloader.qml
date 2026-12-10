import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

Scope {
    id: root

    property bool open: false
    property string url: ""
    property string format: "video"          // "video" (MP4) or "audio" (MP3)
    property int quality: 1080               // 480, 720 or 1080 (video only)
    property bool busy: false
    property real progress: 0                // 0..1
    property string status: "Paste a YouTube URL and press Enter"

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string musicDir: homeDir + "/Music"
    readonly property string moviesDir: homeDir + "/Movies"
    readonly property string outDir: format === "audio" ? musicDir : moviesDir

    // ───────────── Download Logic ─────────────
    function startDownload() {
        const u = root.url.trim();
        if (!u || root.busy) return;

        const dir = root.outDir;
        const base = [
            "yt-dlp",
            "--newline",                     // one progress line per update, easy to parse
            "--no-playlist",
            "-P", dir,
            "-o", "%(title)s [%(id)s].%(ext)s"
        ];

        let fmtArgs;
        if (root.format === "audio") {
            // Best-quality MP3, ffmpeg does the conversion
            fmtArgs = ["-x", "--audio-format", "mp3", "--audio-quality", "0"];
        } else {
            // Best video at or below the chosen height, plus best audio, merged into MP4
            const h = root.quality;
            fmtArgs = [
                "-f", "bv*[height<=" + h + "]+ba/b[height<=" + h + "]",
                "--merge-output-format", "mp4"
            ];
        }

        root.busy = true;
        root.progress = 0;
        root.status = "Starting…";
        // Passed as an argv array, not through a shell, so the URL can't inject commands
        ytProc.command = base.concat(fmtArgs, [u]);
        ytProc.running = true;
    }

    function cancelDownload() {
        if (ytProc.running) ytProc.running = false;
    }

    // IPC helper so a keybind can do: qs ipc call ytdl download "$(wl-paste)"
    function queue(u): void {
        root.url = u;
        root.open = true;
        root.startDownload();
    }

    Process {
        id: ytProc

        stdout: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (!line) return;
                const m = line.match(/\[download\]\s+([\d.]+)%/);
                if (m) root.progress = parseFloat(m[1]) / 100;
                root.status = line;
            }
        }

        stderr: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (line) root.status = line;
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.busy = false;
            if (exitCode === 0) {
                root.progress = 1;
                root.status = "Done → " + root.outDir.replace(root.homeDir, "~");
            } else {
                root.status = "Failed (exit " + exitCode + ")";
            }
        }
    }

    // ───────────── IPC Control ─────────────
    // qs ipc call ytdl toggle | open | close | download "<url>"
    IpcHandler {
        target: "ytdl"
        function toggle(): void { root.open = !root.open; }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
        function download(u: string): void { root.queue(u); }
    }

    // ───────────── UI Overlay ─────────────
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            visible: root.open && Hyprland.focusedMonitor?.name === modelData.name

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "qs-ytdl"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            onVisibleChanged: if (visible) keys.forceActiveFocus()

            // Click outside card to close
            MouseArea {
                anchors.fill: parent
                onClicked: root.open = false
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 580
                height: 300
                radius: 8
                color: Theme.surface
                border.width: 1
                border.color: Theme.overlay

                // Swallow clicks inside the card
                MouseArea {
                    anchors.fill: parent
                    onClicked: keys.forceActiveFocus()
                }

                FocusScope {
                    id: keys
                    anchors.fill: parent
                    focus: true

                    Keys.onEscapePressed: root.open = false

                    // ───── Reusable selectable chip ─────
                    component Chip: Rectangle {
                        property string label: ""
                        property bool active: false
                        property bool dimmed: false
                        signal picked()

                        height: 28
                        width: chipText.implicitWidth + 20
                        radius: 6
                        color: active ? Theme.accent : Theme.overlay
                        opacity: dimmed ? 0.4 : 1

                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: parent.label
                            color: parent.active ? Theme.accentText : Theme.text
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 3
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !parent.dimmed
                            cursorShape: parent.dimmed ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: parent.picked()
                        }
                    }

                    // ───── Header ─────
                    Text {
                        id: title
                        anchors { left: parent.left; top: parent.top; leftMargin: 16; topMargin: 16 }
                        text: "󰗃  YouTube Download"
                        color: Theme.text
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                    }

                    // Format selector (MP4 / MP3)
                    Row {
                        id: formatRow
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: title.verticalCenter }
                        spacing: 6

                        Chip {
                            label: "MP4"
                            active: root.format === "video"
                            dimmed: root.busy
                            onPicked: root.format = "video"
                        }
                        Chip {
                            label: "MP3"
                            active: root.format === "audio"
                            dimmed: root.busy
                            onPicked: root.format = "audio"
                        }
                    }

                    // Quality selector (video only)
                    Row {
                        id: qualityRow
                        anchors { left: parent.left; top: title.bottom; leftMargin: 16; topMargin: 14 }
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Quality"
                            color: Theme.muted
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 3
                            rightPadding: 4
                        }

                        Repeater {
                            model: [480, 720, 1080]
                            delegate: Chip {
                                required property int modelData
                                label: modelData + "p"
                                active: root.quality === modelData
                                dimmed: root.busy || root.format === "audio"
                                onPicked: root.quality = modelData
                            }
                        }
                    }

                    // URL input
                    Rectangle {
                        id: inputBox
                        anchors { left: parent.left; right: parent.right; top: qualityRow.bottom; leftMargin: 16; rightMargin: 16; topMargin: 14 }
                        height: 36
                        radius: 6
                        color: Theme.overlay

                        TextInput {
                            id: urlInput
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
                            text: root.url
                            color: Theme.text
                            selectionColor: Theme.accent
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 1
                            clip: true
                            readOnly: root.busy
                            onTextEdited: root.url = text
                            onAccepted: root.startDownload()

                            Text {
                                anchors.fill: parent
                                visible: urlInput.text.length === 0
                                text: "https://youtube.com/watch?v=…"
                                color: Theme.muted
                                font: urlInput.font
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }

                    // Progress bar
                    Rectangle {
                        id: track
                        anchors { left: parent.left; right: parent.right; top: inputBox.bottom; leftMargin: 16; rightMargin: 16; topMargin: 18 }
                        height: 6
                        radius: 3
                        color: Theme.overlay

                        Rectangle {
                            width: track.width * root.progress
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                            Behavior on width { NumberAnimation { duration: 150 } }
                        }
                    }

                    // Status line
                    Text {
                        id: statusText
                        anchors { left: parent.left; right: parent.right; top: track.bottom; leftMargin: 16; rightMargin: 16; topMargin: 12 }
                        text: root.status
                        color: Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 3
                        elide: Text.ElideRight
                    }

                    // Footer: save location
                    Text {
                        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 16; bottomMargin: 14 }
                        text: "→ " + root.outDir.replace(root.homeDir, "~")
                        color: Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 4
                    }

                    // Footer: hints / cancel
                    Text {
                        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 16; bottomMargin: 14 }
                        text: root.busy ? "Cancel" : "Enter download   Esc close"
                        color: root.busy ? Theme.accent : Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 4

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.busy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cancelDownload()
                        }
                    }
                }
            }
        }
    }
}
