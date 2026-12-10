import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs

// Minimal calculator that slides in from the right edge.
// The slide is done here in QML, so it works with Hyprland animations disabled.
Scope {
    id: root

    property bool open: false

    // ───────────── Calculator state ─────────────
    property string cur: "0"      // number being typed / shown
    property string acc: ""       // stored left operand
    property string op: ""        // pending operator
    property bool fresh: false    // next digit starts a new number

    function fmt(n) {
        if (!isFinite(n)) return "Error";
        return String(parseFloat(n.toPrecision(12)));
    }
    function digit(d) {
        if (cur === "Error" || fresh) { cur = d; fresh = false; }
        else if (cur === "0") cur = d;
        else if (cur.length < 14) cur += d;
    }
    function dot() {
        if (cur === "Error" || fresh) { cur = "0."; fresh = false; }
        else if (cur.indexOf(".") < 0) cur += ".";
    }
    function compute() {
        if (op === "" || acc === "") return;
        const a = parseFloat(acc), b = parseFloat(cur);
        let r = 0;
        switch (op) {
        case "+": r = a + b; break;
        case "−": r = a - b; break;
        case "×": r = a * b; break;
        case "÷": r = (b === 0) ? NaN : a / b; break;
        }
        cur = fmt(r);
        acc = "";
        op = "";
    }
    function operator(o) {
        if (cur === "Error") return;
        if (op !== "" && fresh) { op = o; return; }   // changed my mind about the operator
        if (op !== "") compute();                     // chain: 1 + 2 + ...
        acc = cur;
        op = o;
        fresh = true;
    }
    function equals() {
        if (op === "") return;
        compute();
        fresh = true;
    }
    function percent() {
        if (cur === "Error") return;
        cur = fmt(parseFloat(cur) / 100);
        fresh = true;
    }
    function clear() {
        cur = "0"; acc = ""; op = ""; fresh = false;
    }
    function backspace() {
        if (fresh || cur === "Error") return;
        cur = (cur.length <= 1 || (cur.length === 2 && cur[0] === "-")) ? "0" : cur.slice(0, -1);
    }

    function handleKey(event) {
        const t = event.text;
        if (t >= "0" && t <= "9" && t.length === 1) digit(t);
        else if (t === ".") dot();
        else if (t === "+") operator("+");
        else if (t === "-") operator("−");
        else if (t === "*") operator("×");
        else if (t === "/") operator("÷");
        else if (t === "%") percent();
        else if (t === "=" || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) equals();
        else if (event.key === Qt.Key_Backspace) backspace();
        else if (event.key === Qt.Key_Delete || t === "c" || t === "C") clear();
        else if (event.key === Qt.Key_Escape) root.open = false;
        else return;
        event.accepted = true;
    }

    // Hyprland binds call these:  qs ipc call calculator toggle
    IpcHandler {
        target: "calculator"
        function toggle(): void { root.open = !root.open; }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
    }

    // ───────────── One calculator key ─────────────
    component Key: Rectangle {
        id: key
        property string label: ""
        property string kind: "num"      // num | op | eq | ac
        property int colSpan: 1
        property int rowSpan: 1
        signal activated()

        Layout.columnSpan: colSpan
        Layout.rowSpan: rowSpan
        Layout.fillWidth: true
        Layout.fillHeight: true

        radius: 6
        color: kind === "eq" ? (area.containsMouse ? Theme.hover : Theme.accent)
             : kind === "num" ? (area.containsMouse ? Theme.overlay : Qt.alpha(Theme.overlay, 0.55))
             : (area.containsMouse ? Theme.overlay : Qt.alpha(Theme.overlay, 0.25))
        scale: area.pressed ? 0.96 : 1.0
        Behavior on scale { NumberAnimation { duration: 70 } }

        Text {
            anchors.centerIn: parent
            text: key.label
            color: key.kind === "eq" ? Theme.accentText
                 : key.kind === "op" ? Theme.accent
                 : key.kind === "ac" ? Theme.red
                 : Theme.text
            font.family: Theme.fontName
            font.pixelSize: Theme.fontSize + 2
            font.bold: true
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: key.activated()
        }
    }

    // ───────────── Window (one per monitor, shown on the focused one) ─────────────
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            // stay mapped while the slide-out animation is still running
            visible: Hyprland.focusedMonitor?.name === modelData.name
                     && (root.open || card.x < win.width - 1)

            // anchored to the right edge only => vertically centred
            anchors { right: true }
            implicitWidth: card.width + 12
            implicitHeight: card.height
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-calculator"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            // click anywhere else to close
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
                Keys.onPressed: event => root.handleKey(event)

                Rectangle {
                    id: card
                    width: 280
                    height: 412
                    radius: 8
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.overlay

                    // slide in from the right edge of the screen
                    x: root.open ? 0 : win.width
                    Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                    MouseArea {
                        anchors.fill: parent
                        onPressed: focusScope.forceActiveFocus()
                    }

                    // ───── Display ─────
                    Column {
                        id: display
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        height: 84
                        spacing: 4

                        Text {
                            width: parent.width
                            height: 20
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignBottom
                            text: root.acc !== "" ? root.acc + " " + root.op : ""
                            color: Theme.muted
                            elide: Text.ElideLeft
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 2
                        }

                        Text {
                            width: parent.width
                            height: 56
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                            text: root.cur
                            color: Theme.text
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 16
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize + 15
                            font.bold: true
                        }
                    }

                    // ───── Keys ─────
                    GridLayout {
                        anchors { left: parent.left; right: parent.right; top: display.bottom; bottom: parent.bottom
                                  leftMargin: 16; rightMargin: 16; topMargin: 12; bottomMargin: 16 }
                        columns: 4
                        rowSpacing: 6
                        columnSpacing: 6

                        Key { label: "AC"; kind: "ac"; onActivated: root.clear() }
                        Key { label: "%";  kind: "op"; onActivated: root.percent() }
                        Key { label: "÷";  kind: "op"; onActivated: root.operator("÷") }
                        Key { label: "×";  kind: "op"; onActivated: root.operator("×") }

                        Key { label: "7"; onActivated: root.digit("7") }
                        Key { label: "8"; onActivated: root.digit("8") }
                        Key { label: "9"; onActivated: root.digit("9") }
                        Key { label: "−"; kind: "op"; onActivated: root.operator("−") }

                        Key { label: "4"; onActivated: root.digit("4") }
                        Key { label: "5"; onActivated: root.digit("5") }
                        Key { label: "6"; onActivated: root.digit("6") }
                        Key { label: "+"; kind: "op"; onActivated: root.operator("+") }

                        Key { label: "1"; onActivated: root.digit("1") }
                        Key { label: "2"; onActivated: root.digit("2") }
                        Key { label: "3"; onActivated: root.digit("3") }
                        Key { label: "="; kind: "eq"; rowSpan: 2; onActivated: root.equals() }

                        Key { label: "0"; colSpan: 2; onActivated: root.digit("0") }
                        Key { label: "."; onActivated: root.dot() }
                    }
                }
            }
        }
    }
}
