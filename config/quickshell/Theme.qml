pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // Surfaces
    readonly property color bar:      Qt.rgba(0x0b/255, 0x0b/255, 0x0b/255, 0.6) // translucent bar background
    readonly property color surface:  "#080808"   // opaque cards/panels
    readonly property color overlay:  "#202329"   // selection, search fields, card borders
    readonly property color muted:    "#5a5f6b"   // dim labels, placeholders

    // Text
    readonly property color text:     "#d7dae0"   // primary text

    // Workspaces
    readonly property color accent:     "#8fb4de" // active workspace pill, highlights, cursor
    readonly property color accentText: "#080808" // high-contrast text on top of accent
    readonly property color inactive:   "#8d9199" // inactive workspace numbers

    // States
    readonly property color hover:    "#f0894a"   // hovered buttons/elements
    readonly property color red:      "#e5545a"   // alerts, DND, critical notifications

    // Modules
    readonly property color clock:    "#ecc46a"
    readonly property color wifi:     "#5cd0e0"
    readonly property color bt:       "#a67cf0"
    readonly property color audio:    "#57d9a3"

    // Font & Layout
    readonly property string fontName: "CaskaydiaMono Nerd Font Propo"
    readonly property int fontSize: 15
    readonly property int barHeight: 34
    readonly property string terminal: "kitty"
}
