import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.bar

// Always-on-screen minimal To-Do HUD reading from ~/Docs/Brain.
// Sits below a top-docked bar (e.g. the Omarchy style) automatically.
Scope {
    id: root

    // Gap between the bar / screen edge and the card
    readonly property int gap: 12
    readonly property int topMargin: BarState.topInset > 0 ? BarState.topInset + gap : 18
    readonly property int leftMargin: BarState.topInset > 0 ? gap : 18

    IpcHandler {
        target: "brain"
        function toggle(): void { BrainStore.visible = !BrainStore.visible; }
        function show(): void   { BrainStore.visible = true; }
        function hide(): void   { BrainStore.visible = false; }
        function pin(): void    { BrainStore.pinnedTop = !BrainStore.pinnedTop; }
        function reload(): void { BrainStore.reloadAll(); }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property int maxTotalHeight: Math.max(320, modelData.height - Math.max(Theme.barHeight, BarState.topInset) - 36)

            visible: BrainStore.visible
            anchors { top: true; left: true }
            margins { top: root.topMargin; left: root.leftMargin }

            implicitWidth: 348
            implicitHeight: Math.min(todoCard.implicitHeight, maxTotalHeight)
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: BrainStore.pinnedTop ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "qs-brain"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            TodoCard {
                id: todoCard
                width: parent.width
                maxBodyHeight: Math.max(160, win.maxTotalHeight - 84)
            }
        }
    }
}
