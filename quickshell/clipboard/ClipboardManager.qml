import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

// Clipboard history. Needs: wl-clipboard + cliphist
Scope {
    id: root

    property bool open: false
    property bool startWatchers: true     // set to false if you already run `wl-paste --watch cliphist store` elsewhere
    property var all: []                  // [{ id, line, text, isImage }]

    // ───────────── Record clipboard changes ─────────────
    Process {
        running: root.startWatchers
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
    }
    Process {
        running: root.startWatchers
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
    }

    // ───────────── Read history ─────────────
    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    const tab = line.indexOf("\t");
                    if (line === "" || tab < 0) continue;
                    const body = line.slice(tab + 1);
                    out.push({
                        id: line.slice(0, tab),
                        line: line,
                        text: body,
                        isImage: body.indexOf("[[ binary data") === 0
                    });
                }
                root.all = out;
            }
        }
    }
    function refresh() { listProc.running = true; }
    onOpenChanged: if (open) refresh()

    // ───────────── Actions ─────────────
    function copy(entry) {
        if (!entry) return;
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", entry.id]);
        root.open = false;
    }

    Process {
        id: delProc
        property string target: ""
        command: ["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", target]
        onExited: root.refresh()
    }
    function remove(entry) {
        if (!entry) return;
        delProc.target = entry.line;
        delProc.running = true;
    }

    Process {
        id: wipeProc
        command: ["cliphist", "wipe"]
        onExited: root.refresh()
    }
    function wipe() { wipeProc.running = true; }

    // Hyprland binds call these:  qs ipc call clipboard toggle
    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.open = !root.open; }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
    }

    // ───────────── UI ─────────────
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
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-clipboard"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            onVisibleChanged: {
                if (visible) {
                    search.text = "";
                    list.currentIndex = 0;
                    search.forceActiveFocus();
                }
            }

            readonly property var entries: {
                if (!visible) return [];
                const q = search.text.trim().toLowerCase();
                if (q === "") return root.all;
                return root.all.filter(e => e.text.toLowerCase().indexOf(q) >= 0);
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.open = false
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 520
                height: 480
                radius: 8
                color: Theme.surface
                border.width: 1
                border.color: Theme.overlay

                MouseArea { anchors.fill: parent }

                // ───── Search ─────
                Rectangle {
                    id: searchBox
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                    height: 44
                    radius: 6
                    color: Theme.overlay

                    Text {
                        id: icon
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        text: "󰅍"
                        color: Theme.accent
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize + 2
                    }

                    TextInput {
                        id: search
                        anchors { left: icon.right; leftMargin: 10; right: parent.right; rightMargin: 14
                                  verticalCenter: parent.verticalCenter }
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize
                        clip: true

                        onTextChanged: list.currentIndex = 0

                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier;
                            if (event.key === Qt.Key_Escape) root.open = false;
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                root.copy(win.entries[list.currentIndex]);
                            else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N))
                                list.incrementCurrentIndex();
                            else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P))
                                list.decrementCurrentIndex();
                            else if (ctrl && event.key === Qt.Key_D)
                                root.remove(win.entries[list.currentIndex]);
                            else return;
                            event.accepted = true;
                        }

                        Text {
                            visible: search.text === ""
                            text: "Search clipboard"
                            color: Theme.muted
                            font: search.font
                        }
                    }
                }

                // ───── History list ─────
                ListView {
                    id: list
                    anchors { left: parent.left; right: parent.right; top: searchBox.bottom; bottom: footer.top
                              leftMargin: 16; rightMargin: 16; topMargin: 10 }
                    clip: true
                    model: win.entries
                    currentIndex: 0
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0
                    spacing: 2

                    highlight: Rectangle { radius: 6; color: Theme.overlay }

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: 38

                        Text {
                            id: glyph
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            text: row.modelData.isImage ? "󰋩" : "󰅍"
                            color: row.modelData.isImage ? Theme.accent : Theme.muted
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize
                        }

                        Text {
                            anchors { left: glyph.right; leftMargin: 12; right: del.left; rightMargin: 8
                                      verticalCenter: parent.verticalCenter }
                            text: row.modelData.text
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            color: row.index === list.currentIndex ? Theme.text : Theme.inactive
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 2
                        }

                        Text {
                            id: del
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            visible: row.index === list.currentIndex
                            text: "×"
                            color: delArea.containsMouse ? Theme.red : Theme.muted
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize + 2
                            MouseArea {
                                id: delArea
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.remove(row.modelData)
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.rightMargin: 36        // leave the × clickable
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: list.currentIndex = row.index
                            onClicked: root.copy(row.modelData)
                        }
                    }
                }

                Text {
                    visible: win.entries.length === 0
                    anchors.centerIn: list
                    text: root.all.length === 0 ? "Clipboard is empty" : "No results"
                    color: Theme.muted
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontSize - 2
                }

                // ───── Footer ─────
                Item {
                    id: footer
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 38

                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        height: 1
                        color: Theme.overlay
                    }

                    Text {
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        text: "Enter copy   Ctrl+D delete"
                        color: Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 3
                    }

                    Text {
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        visible: root.all.length > 0
                        text: "Clear all"
                        color: clearArea.containsMouse ? Theme.red : Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 3
                        font.bold: true
                        MouseArea {
                            id: clearArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wipe()
                        }
                    }
                }
            }
        }
    }
}
