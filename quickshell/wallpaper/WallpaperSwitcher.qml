import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

// Wallpaper picker that slides down from the top edge, with thumbnail previews.
// By default Quickshell also draws the wallpaper itself (no extra program needed).
Scope {
    id: root

    // ───────────── Settings ─────────────
    property string wallDir: Quickshell.env("HOME") + "/Pics/Walls"

    // Leave EMPTY to let Quickshell draw the wallpaper (default).
    // Or set a shell command to use your own wallpaper program; "$1" is the chosen file. Examples:
    //   'swww img "$1" --transition-type fade'
    //   'awww img "$1"'
    //   'swaybg -i "$1" -m fill'      (kill the old swaybg first)
    // For hyprpaper, use whichever hyprctl/IPC form your version documents.
    property string setCommand: ""

    // ───────────── State ─────────────
    property bool open: false
    property var walls: []            // full paths
    property string current: ""       // wallpaper in use
    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/quickshell-wallpaper"

    function baseName(p) { return p.split("/").pop(); }

    // list the wallpapers
    Process {
        id: scan
        command: ["sh", "-c",
            'find "$1" -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) | sort',
            "sh", root.wallDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.split("\n").filter(l => l !== "");
                root.walls = list;
                const i = list.indexOf(root.current);
                list_index.value = i >= 0 ? i : 0;
            }
        }
    }
    QtObject { id: list_index; property int value: 0 }

    // remember the last wallpaper across restarts
    Process {
        running: true
        command: ["sh", "-c", 'cat "$1" 2>/dev/null', "sh", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: root.current = text.trim()
        }
    }

    onOpenChanged: if (open) scan.running = true

    function apply(path) {
        if (!path) return;
        current = path;
        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$(dirname "$2")"; printf "%s" "$1" > "$2"', "sh", path, stateFile]);
        if (setCommand !== "")
            Quickshell.execDetached(["sh", "-c", setCommand, "sh", path]);
    }

    // qs ipc call wallpapers toggle
    IpcHandler {
        target: "wallpapers"
        function toggle(): void { root.open = !root.open; }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
    }

    // ───────────── Built-in wallpaper layer ─────────────
    Variants {
        model: root.setCommand === "" ? Quickshell.screens : []

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "qs-wallpaper"
            color: Theme.surface
            visible: root.current !== ""

            Image {
                id: bg
                anchors.fill: parent
                source: root.current !== "" ? "file://" + root.current : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: parent.width
                sourceSize.height: parent.height

                onStatusChanged: if (status === Image.Ready) fade.restart()
                NumberAnimation on opacity {
                    id: fade
                    from: 0; to: 1
                    duration: 350
                    running: false
                }
            }
        }
    }

    // ───────────── Picker (slides down from the top) ─────────────
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            visible: Hyprland.focusedMonitor?.name === modelData.name
                     && (root.open || card.y > -card.height + 1)

            // anchored to the top only => centred horizontally
            anchors { top: true }
            implicitWidth: card.width
            implicitHeight: card.height - 10
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-wallpaper-picker"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            HyprlandFocusGrab {
                windows: [win]
                active: win.visible && root.open
                onCleared: root.open = false
            }

            onVisibleChanged: if (visible) focusScope.forceActiveFocus()

            FocusScope {
                id: focusScope
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) root.open = false;
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        root.apply(root.walls[list.currentIndex]);
                    else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) list.incrementCurrentIndex();
                    else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) list.decrementCurrentIndex();
                    else return;
                    event.accepted = true;
                }

                Rectangle {
                    id: card
                    width: Math.min(win.modelData.width - 80, 1180)
                    height: 200
                    radius: 10
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.overlay

                    // slide down from the top edge (top corners sit above the screen)
                    y: root.open ? -10 : -height
                    Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

                    MouseArea {
                        anchors.fill: parent
                        onPressed: focusScope.forceActiveFocus()
                    }

                    ListView {
                        id: list
                        anchors { left: parent.left; right: parent.right; top: parent.top
                                  leftMargin: 18; rightMargin: 18; topMargin: 24 }
                        height: 154
                        orientation: ListView.Horizontal
                        spacing: 12
                        clip: true
                        model: root.walls
                        currentIndex: list_index.value
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 120

                        onCurrentIndexChanged: list_index.value = currentIndex

                        WheelHandler {
                            target: null
                            onWheel: event => {
                                list.contentX = Math.max(0, Math.min(
                                    list.contentWidth - list.width, list.contentX - event.angleDelta.y));
                            }
                        }

                        delegate: Item {
                            id: thumb
                            required property string modelData
                            required property int index
                            readonly property bool selected: index === list.currentIndex
                            readonly property bool isCurrent: modelData === root.current

                            width: 224
                            height: list.height

                            Rectangle {
                                id: frame
                                width: parent.width
                                height: 126
                                radius: 6
                                color: Theme.overlay
                                clip: true
                                border.width: thumb.selected ? 2 : 0
                                border.color: Theme.accent

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: thumb.selected ? 2 : 0
                                    source: "file://" + thumb.modelData
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize.width: 320
                                    sourceSize.height: 180
                                    opacity: thumb.selected ? 1 : 0.7
                                }
                            }

                            Text {
                                anchors { left: parent.left; right: parent.right; top: frame.bottom; topMargin: 8 }
                                text: (thumb.isCurrent ? "● " : "") + root.baseName(thumb.modelData)
                                elide: Text.ElideMiddle
                                color: thumb.isCurrent ? Theme.accent
                                     : thumb.selected ? Theme.text : Theme.muted
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontSize - 3
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: list.currentIndex = thumb.index
                                onClicked: root.apply(thumb.modelData)
                            }
                        }
                    }

                    Text {
                        visible: root.walls.length === 0
                        anchors.centerIn: parent
                        text: "No images found in " + root.wallDir
                        color: Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
            }
        }
    }
}
