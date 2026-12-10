import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs

Scope {
    id: root

    property bool open: false

    function launch(entry) {
        if (!entry) return;
        if (entry.runInTerminal) {
            const cmd = [Theme.terminal, "-e"];
            for (let i = 0; i < entry.command.length; i++) cmd.push(entry.command[i]);
            Quickshell.execDetached(cmd);
        } else {
            entry.execute();
        }
        root.open = false;
    }

    // Hyprland binds call these:  qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle(): void { root.open = !root.open; }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            visible: root.open && Hyprland.focusedMonitor?.name === modelData.name

            // Full-screen transparent layer so a click outside the card closes it
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-launcher"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            onVisibleChanged: {
                if (visible) {
                    search.text = "";
                    grid.currentIndex = 0;
                    search.forceActiveFocus();
                }
            }

            // Filtered + sorted app list (prefix matches first, then name order)
            readonly property var apps: {
                if (!visible) return [];
                const q = search.text.trim().toLowerCase();
                const all = DesktopEntries.applications.values;
                const scored = [];
                for (let i = 0; i < all.length; i++) {
                    const e = all[i];
                    if (e.noDisplay) continue;
                    const name = e.name.toLowerCase();
                    let s = 0;
                    if (q === "" || name.startsWith(q)) s = 0;
                    else if (name.includes(q)) s = 1;
                    else if ((e.genericName || "").toLowerCase().includes(q)) s = 2;
                    else continue;
                    scored.push({ e: e, s: s, n: name });
                }
                scored.sort((a, b) => (a.s - b.s) || a.n.localeCompare(b.n));
                return scored.map(x => x.e);
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.open = false
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 552
                height: 536
                radius: 8
                color: Theme.surface
                border.width: 1
                border.color: Theme.overlay

                // swallow clicks so they don't reach the backdrop
                MouseArea { anchors.fill: parent }

                // ───── Search bar ─────
                Rectangle {
                    id: searchBox
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                    height: 44
                    radius: 6
                    color: Theme.overlay

                    Text {
                        id: magnifier
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        text: "󰍉"
                        color: Theme.accent
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize + 2
                    }

                    TextInput {
                        id: search
                        anchors { left: magnifier.right; leftMargin: 10; right: parent.right; rightMargin: 14
                                  verticalCenter: parent.verticalCenter }
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize
                        clip: true

                        onTextChanged: grid.currentIndex = 0

                        Keys.onPressed: event => {
                            switch (event.key) {
                            case Qt.Key_Escape:
                                root.open = false; break;
                            case Qt.Key_Return:
                            case Qt.Key_Enter:
                                root.launch(win.apps[grid.currentIndex]); break;
                            case Qt.Key_Up:    grid.moveCurrentIndexUp();    break;
                            case Qt.Key_Down:  grid.moveCurrentIndexDown();  break;
                            case Qt.Key_Left:  grid.moveCurrentIndexLeft();  break;
                            case Qt.Key_Right: grid.moveCurrentIndexRight(); break;
                            case Qt.Key_Tab:   grid.moveCurrentIndexRight(); break;
                            default: return;
                            }
                            event.accepted = true;
                        }

                        Text {
                            visible: search.text === ""
                            text: "Search"
                            color: Theme.muted
                            font: search.font
                        }
                    }
                }

                // ───── 4 x 4 grid (scrolls if there are more apps) ─────
                GridView {
                    id: grid
                    anchors { left: parent.left; right: parent.right; top: searchBox.bottom; bottom: parent.bottom
                              leftMargin: 16; rightMargin: 16; topMargin: 12; bottomMargin: 16 }
                    cellWidth: width / 4
                    cellHeight: 112
                    clip: true
                    model: win.apps
                    currentIndex: 0
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0

                    highlight: Rectangle {
                        radius: 6
                        color: Theme.overlay
                    }

                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: grid.cellWidth
                        height: grid.cellHeight

                        Column {
                            anchors.centerIn: parent
                            spacing: 8

                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                implicitSize: 48
                                source: Quickshell.iconPath(cell.modelData.icon, "application-x-executable")
                            }

                            Text {
                                width: cell.width - 16
                                horizontalAlignment: Text.AlignHCenter
                                text: cell.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: index === grid.currentIndex ? Theme.text : Theme.inactive
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontSize - 2
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: grid.currentIndex = cell.index
                            onClicked: root.launch(cell.modelData)
                        }
                    }
                }

                Text {
                    visible: win.apps.length === 0
                    anchors.centerIn: grid
                    text: "No results"
                    color: Theme.muted
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }
    }
}
