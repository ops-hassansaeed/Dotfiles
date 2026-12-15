pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Tracks Tailscale state and turns it on/off. Used by the bar and `qs ipc call tailscale ...`
Singleton {
    id: root

    // "running" | "stopped" | "needslogin" | "starting" | "unavailable"
    property string state: "unavailable"
    property string ip: ""
    property int peersOnline: 0
    property bool busy: false

    readonly property bool connected: state === "running"

    function refresh(): void {
        if (!statusProc.running) statusProc.running = true;
    }

    function _run(cmd: var): void {
        if (busy) return;
        busy = true;
        actProc.command = cmd;
        actProc.running = true;
    }

    function up(): void { _run(["tailscale", "up"]); }
    function down(): void { _run(["tailscale", "down"]); }

    // First-time / expired login needs a browser auth link, so run it in a terminal
    function login(): void {
        Quickshell.execDetached([
            "kitty", "--class", "tui-tailscale", "--title", "Tailscale login",
            "-e", "sh", "-c", "tailscale up; printf '\\nPress enter to close...'; read _"
        ]);
    }

    function toggle(): void {
        if (state === "needslogin") login();
        else if (state === "running") down();
        else if (state === "stopped") up();
        else refresh();
    }

    function copyIp(): void {
        if (ip === "") return;
        Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | wl-copy && notify-send 'Tailscale' \"Copied $1\"", "sh", ip]);
    }

    Process {
        id: statusProc
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null;
                try { j = JSON.parse(text); } catch (e) { j = null; }
                if (!j || !j.BackendState) {
                    root.state = "unavailable";
                    root.ip = "";
                    root.peersOnline = 0;
                    return;
                }
                const b = String(j.BackendState).toLowerCase();
                root.state = (b === "running") ? "running"
                           : (b === "stopped") ? "stopped"
                           : (b === "needslogin" || b === "needsmachineauth") ? "needslogin"
                           : "starting";
                root.ip = (j.Self && j.Self.TailscaleIPs && j.Self.TailscaleIPs.length > 0) ? j.Self.TailscaleIPs[0] : "";
                root.peersOnline = j.Peer ? Object.values(j.Peer).filter(p => p.Online).length : 0;
            }
        }
    }

    Process {
        id: actProc
        onExited: {
            root.busy = false;
            root.refresh();
        }
    }

    Timer {
        interval: 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    IpcHandler {
        target: "tailscale"
        function toggle(): void { root.toggle(); }
        function up(): void { root.up(); }
        function down(): void { root.down(); }
        function refresh(): void { root.refresh(); }
        function status(): string { return root.state + (root.ip !== "" ? " " + root.ip : ""); }
    }
}
