import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

// Theme switcher: replaces your switch.sh.
// Scans ~/themes/<Name>/ (Theme.qml, optional theme.conf) and applies the one you pick.
Scope {
    id: root

    property bool open: false
    property string themesDir: Quickshell.env("HOME") + "/themes"
    property var themes: []      // [{ name, colors: { accent: "#...", ... } }]
    property int selected: 0

    readonly property var swatchKeys: ["accent", "clock", "wifi", "bt", "audio", "red"]

    // ───────────── Find themes ─────────────
    function parse(text) {
        const out = [];
        const blocks = text.split("@@@ ");
        for (let i = 1; i < blocks.length; i++) {
            const nl = blocks[i].indexOf("\n");
            if (nl < 0) continue;
            const name = blocks[i].slice(0, nl).trim();
            const body = blocks[i].slice(nl + 1);
            const colors = {};
            const re = /property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"/g;
            let m;
            while ((m = re.exec(body)) !== null) colors[m[1]] = m[2];
            out.push({ name: name, colors: colors });
        }
        out.sort((a, b) => a.name.localeCompare(b.name));
        return out;
    }

    function isCurrent(t) {
        return String(Theme.accent).toLowerCase() === (t.colors.accent || "").toLowerCase();
    }

    function prettyName(n) { return n.replace(/[-_]+/g, " "); }

    Process {
        id: scan
        command: ["sh", "-c",
            'for d in "$1"/*/; do [ -f "$d/Theme.qml" ] || continue; echo "@@@ $(basename "$d")"; cat "$d/Theme.qml"; done',
            "sh", root.themesDir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.themes = root.parse(text);
                let cur = 0;
                for (let i = 0; i < root.themes.length; i++)
                    if (root.isCurrent(root.themes[i])) cur = i;
                root.selected = cur;
            }
        }
    }
    onOpenChanged: if (open) scan.running = true

    // ───────────── Apply ─────────────
    // Same job as switch.sh, plus the Hyprland border.
    // Order matters: Theme.qml is copied before colors.sh runs, since colors.sh
    // reads the new Theme.qml to build the tmux colors.
    //   1. kitty colours      -> ~/.config/kitty/theme.conf   (+ live reload)
    //   2. Hyprland border    -> ~/.config/hypr/theme.lua     (+ applied now with hyprctl eval)
    //   3. Quickshell theme   -> ~/.config/quickshell/Theme.qml
    //   4. tmux status bar    -> ~/.config/tmux/colors.sh     (+ live reload if tmux is running)
    //   5. GTK4 / Nautilus    -> ~/.config/gtk-4.0/gtk.css    (built from Theme.qml by gtk-sync.py)
    //   6. Papirus folders    -> ~/.local/share/icons/QS-Papirus-{A,B} (icon-sync.py)
    //   7. Obsidian snippet    -> ~/Docs/Brain/.obsidian/snippets/quickshell-theme.css (obsidian-sync.py)
    function apply(theme) {
    if (!theme) return;
    Quickshell.execDetached(["sh", "-c",
        'T="$1/$2"; C="${XDG_CONFIG_HOME:-$HOME/.config}"; '
        + 'if [ -f "$T/theme.conf" ]; then cp "$T/theme.conf" "$C/kitty/theme.conf" && pkill -USR1 kitty; fi; '
        + 'if [ -f "$T/border.lua" ]; then cp "$T/border.lua" "$C/hypr/theme.lua" && hyprctl eval "$(cat "$C/hypr/theme.lua")"; fi; '
        + 'cp "$T/Theme.qml" "$3" && "$C/tmux/colors.sh" "$3"; '
        + 'python3 "$C/quickshell/switcher/vscodium-sync.py" "$3" "$C/kitty/theme.conf"; '
        + 'python3 "$C/quickshell/switcher/gtk-sync.py" "$3"; '
        + 'python3 "$C/quickshell/switcher/icon-sync.py" "$3"; '
        + 'python3 "$C/quickshell/switcher/obsidian-sync.py" "$3" "$HOME/Docs/Brain"',
        "sh", root.themesDir, theme.name, Quickshell.shellPath("Theme.qml")]);

    // Firefox runs separately so it can never break the chain above
    Quickshell.execDetached(["sh", "-c",
        'sleep 1; python3 "$HOME/.config/quickshell/switcher/firefox-sync.py" "$1" "$HOME/.config/kitty/theme.conf"',
        "sh", Quickshell.shellPath("Theme.qml")]);

    root.open = false;
    }

    // qs ipc call themes toggle
    IpcHandler {
        target: "themes"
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
            WlrLayershell.namespace: "qs-themes"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            onVisibleChanged: if (visible) keys.forceActiveFocus()

            MouseArea {
                anchors.fill: parent
                onClicked: root.open = false
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 440
                height: 48 + Math.max(1, root.themes.length) * 54 + 20
                radius: 8
                color: Theme.surface
                border.width: 1
                border.color: Theme.overlay

                MouseArea { anchors.fill: parent }

                FocusScope {
                    id: keys
                    anchors.fill: parent
                    focus: true

                    Keys.onPressed: event => {
                        const n = root.themes.length;
                        if (event.key === Qt.Key_Escape) root.open = false;
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                            root.apply(root.themes[root.selected]);
                        else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab)
                            root.selected = Math.min(n - 1, root.selected + 1);
                        else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
                            root.selected = Math.max(0, root.selected - 1);
                        else if (event.text >= "1" && event.text <= "9" && event.text.length === 1) {
                            // like your switch.sh: press the number to apply that theme
                            const i = parseInt(event.text) - 1;
                            if (i < n) root.apply(root.themes[i]);
                        }
                        else return;
                        event.accepted = true;
                    }

                    // ───── Header ─────
                    Item {
                        id: header
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        height: 48

                        Text {
                            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                            text: "Themes"
                            color: Theme.text
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                        }
                        Text {
                            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                            text: "1-9 apply   Enter select"
                            color: Theme.muted
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 3
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 1
                            color: Theme.overlay
                        }
                    }

                    // ───── Theme rows ─────
                    Column {
                        anchors { left: parent.left; right: parent.right; top: header.bottom
                                  leftMargin: 10; rightMargin: 10; topMargin: 10 }
                        spacing: 0

                        Repeater {
                            model: root.themes

                            delegate: Rectangle {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property bool current: root.isCurrent(modelData)

                                width: parent.width
                                height: 54
                                radius: 6
                                color: index === root.selected ? Theme.overlay : "transparent"

                                Text {
                                    id: num
                                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                    text: row.index + 1
                                    color: Theme.muted
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontSize - 2
                                }

                                Text {
                                    anchors { left: num.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                                    text: root.prettyName(row.modelData.name)
                                    color: row.index === root.selected ? Theme.text : Theme.inactive
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontSize
                                    font.bold: row.current
                                }

                                // colour swatches + current marker
                                Row {
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    spacing: 6

                                    Repeater {
                                        model: root.swatchKeys
                                        delegate: Rectangle {
                                            required property string modelData
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: row.modelData.colors[modelData] || Theme.muted
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        leftPadding: 6
                                        visible: row.current
                                        text: "●"
                                        color: Theme.accent
                                        font.family: Theme.fontName
                                        font.pixelSize: Theme.fontSize - 3
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPositionChanged: root.selected = row.index
                                    onClicked: root.apply(row.modelData)
                                }
                            }
                        }
                    }

                    Text {
                        visible: root.themes.length === 0
                        anchors { horizontalCenter: parent.horizontalCenter; top: header.bottom; topMargin: 20 }
                        text: "No themes found in " + root.themesDir
                        color: Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
            }
        }
    }
}
