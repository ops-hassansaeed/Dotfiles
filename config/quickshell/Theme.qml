pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // Surfaces
    readonly property color bar:      Qt.rgba(0x1e/255, 0x12/255, 0x15/255, 0.6) // translucent bar background
    readonly property color surface:  "#140c0e"   // opaque cards/panels
    readonly property color overlay:  "#33202a"   // selection, search fields, card borders
    readonly property color muted:    "#8a666d"   // dim labels, placeholders

    // Text
    readonly property color text:     "#ecdadc"   // primary text

    // Workspaces
    readonly property color accent:     "#f2677a" // active workspace pill, highlights, cursor
    readonly property color accentText: "#140c0e" // high-contrast text on top of accent
    readonly property color inactive:   "#b89a9f" // inactive workspace numbers

    // States
    readonly property color hover:    "#ffb86b"   // hovered buttons/elements
    readonly property color red:      "#ff4d4d"   // alerts, DND, critical notifications

    // Modules
    readonly property color clock:    "#f5c26b"
    readonly property color wifi:     "#6fd3e0"
    readonly property color bt:       "#c79bf2"
    readonly property color audio:    "#8fd694"

    // Font & Layout
    readonly property string fontName: "CaskaydiaMono Nerd Font Propo"
    readonly property int fontSize: 15
    readonly property int barHeight: 34
    readonly property string terminal: "kitty"
}
