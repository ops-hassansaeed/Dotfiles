pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // Surfaces
    readonly property color bar:      Qt.rgba(0x24/255, 0x28/255, 0x3b/255, 0.6) // translucent bar background
    readonly property color surface:  "#1a1b26"   // opaque cards/panels
    readonly property color overlay:  "#292e42"   // selection, search fields, card borders
    readonly property color muted:    "#565f89"   // dim labels, placeholders

    // Text
    readonly property color text:     "#c0caf5"   // primary text

    // Workspaces
    readonly property color accent:     "#7aa2f7" // active workspace pill, highlights, cursor
    readonly property color accentText: "#1a1b26" // high-contrast text on top of accent
    readonly property color inactive:   "#9aa5ce" // inactive workspace numbers

    // States
    readonly property color hover:    "#ff9e64"   // hovered buttons/elements
    readonly property color red:      "#f7768e"   // alerts, DND, critical notifications

    // Modules
    readonly property color clock:    "#e0af68"
    readonly property color wifi:     "#7dcfff"
    readonly property color bt:       "#bb9af7"
    readonly property color audio:    "#9ece6a"

    // Font & Layout
    readonly property string fontName: "CaskaydiaMono Nerd Font Propo"
    readonly property int fontSize: 15
    readonly property int barHeight: 34
    readonly property string terminal: "kitty"
}
