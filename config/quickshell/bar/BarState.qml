pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Holds which bar style is active, persists it, and exposes `qs ipc call bar ...`
Singleton {
    id: root

    // Add new styles here, then mount them in shell.qml
    readonly property var styles: ["classic", "omarchy"]
    property string style: "classic"

    // Height of a bar docked to the TOP edge (0 if the active bar is at the bottom).
    // Used by the Brain HUD so it sits below a top bar instead of under it.
    readonly property int topInset: style === "omarchy" ? 26 : 0

    readonly property string path: Quickshell.env("HOME") + "/.local/state/quickshell-bar-style"

    function set(name: string): void {
        if (styles.indexOf(name) < 0) return;
        style = name;
        file.setText(name + "\n");
    }

    function cycle(): void {
        const i = styles.indexOf(style);
        set(styles[(i + 1) % styles.length]);
    }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        onLoaded: {
            const s = text().trim();
            if (root.styles.indexOf(s) >= 0 && s !== root.style) root.style = s;
        }
        onFileChanged: reload()
    }

    IpcHandler {
        target: "bar"
        function set(name: string): void { root.set(name); }
        function cycle(): void { root.cycle(); }
        function get(): string { return root.style; }
    }
}
