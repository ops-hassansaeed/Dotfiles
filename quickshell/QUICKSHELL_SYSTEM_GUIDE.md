# Quickshell Desktop System Guide & AI Developer Specification

> **Target Audience**: AI coding agents (LLMs) and developers building, maintaining, or extending this Quickshell system.
> **Environment**: Linux (Arch Linux) | Wayland Compositor: Hyprland (Lua configuration) | Quickshell v0.3.2+ | Terminal: Kitty | Font: `CaskaydiaMono Nerd Font Propo`

---

## 1. System Overview & Philosophy

This repository (`~/.config/quickshell`) implements a complete, modern, high-performance Wayland desktop shell using **Quickshell** (v0.3.2+), written in QtQuick / QML with native Wayland protocols.

### Key Architectural Tenets
1. **Zero Bloat, High Cohesion**: Replaces heavy external daemons (dunst/mako/swaync, rofi/wofi/fuzzel, wlogout, swaylock, etc.) with a single unified, lightweight QML runtime.
2. **Native Wayland Layer Shell**: All UI surfaces use `WlrLayershell` (`WlrLayer.Overlay`, `WlrLayer.Background`, or `WlrLayer.Top`), `Variants` across `Quickshell.screens`, and `HyprlandFocusGrab`.
3. **Single IPC Entry Point**: Modules expose `IpcHandler` blocks. External callers (Hyprland keybindings or CLI scripts) communicate via `qs ipc call <target> <method>`.
4. **Synchronized 3-Way Theming**: Quickshell UI, Kitty terminal colors, and Hyprland active window borders stay perfectly synchronized across theme changes without restarting the compositor.

---

## 2. Directory Layout

```
~/.config/quickshell/
├── shell.qml                         # Root entrypoint (imports & instantiates all modules)
├── Theme.qml                         # Global theming singleton (colors, font, layout contract)
├── quickshell-theme-agent-brief.md   # Palette generator contract for theme authoring
├── QUICKSHELL_SYSTEM_GUIDE.md        # This specification file
├── bar/
│   └── Bar.qml                       # Bottom status bar (workspaces, clock, system TUI modules)
├── calculator/
│   └── Calculator.qml                # Slide-in calculator flyout with full keyboard navigation
├── calendar/
│   ├── CalendarState.qml             # Calendar state singleton (view month/year, toggle cooldown)
│   └── CalendarPopup.qml             # 6x7 month calendar popup anchored above the bottom clock
├── clipboard/
│   └── ClipboardManager.qml          # Cliphist clipboard manager with fuzzy search and deletion
├── launcher/
│   └── Launcher.qml                  # Application launcher (DesktopEntries, 4x4 grid, search)
├── lock/
│   ├── Lock.qml                      # WlSessionLock session lockscreen with PAM authentication
│   └── pam.d/
│       └── password                  # Local PAM service configuration file
├── notifications/
│   ├── Notifs.qml                    # Notification server singleton & state daemon (replaces swaync)
│   ├── NotificationItem.qml          # Reusable notification card (for toasts and center)
│   ├── NotificationPopups.qml        # Floating overlay toast stack with auto-dismiss timers
│   └── NotificationCenter.qml        # Flyout history tray with DND toggle and clear-all
├── switcher/
│   └── ThemeSwitcher.qml             # Theme picker: scans ~/themes/, applies Kitty + Hyprland + QS
└── wallpaper/
    └── WallpaperSwitcher.qml         # Wallpaper carousel picker + native Wayland background renderer
```

---

## 3. Core Framework Rules & Conventions

### 3.1. QML Imports & Module Resolution
- `shell.qml` imports child directories using the `qs.<dirname>` namespace:
  ```qml
  import Quickshell
  import qs.bar
  import qs.notifications
  import qs.launcher
  import qs.calculator
  import qs.clipboard
  import qs.calendar
  import qs.switcher
  import qs.lock
  import qs.wallpaper
  ```
- Sub-components import the root config using `import qs` (which gives access to `Theme.qml`).

### 3.2. Multi-Monitor Handling (`Variants`)
Every overlay and window that must appear on screens uses `Variants`:
```qml
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        // Rule: Only render overlay popups on the currently focused monitor!
        visible: Hyprland.focusedMonitor?.name === modelData.name && root.open
        ...
    }
}
```
*Exception*: The `Bar` renders on **all** monitors (no `focusedMonitor` filter).

### 3.3. Window Layer & Focus Architecture
- **Layer**: Almost all popups use `WlrLayershell.layer: WlrLayer.Overlay`. The wallpaper renderer uses `WlrLayershell.layer: WlrLayer.Background`.
- **Keyboard Focus Modes**:
  - `WlrKeyboardFocus.Exclusive`: Used by modal overlays (`Launcher`, `ClipboardManager`, `ThemeSwitcher`) requiring exclusive key capture.
  - `WlrKeyboardFocus.OnDemand`: Used by non-blocking popups (`Calculator`, `CalendarPopup`, `NotificationCenter`).
- **Outside-Click Dismissal**:
  - *Pattern A (HyprlandFocusGrab)*: For flyouts (`CalendarPopup`, `Calculator`, `NotificationCenter`):
    ```qml
    HyprlandFocusGrab {
        windows: [win]
        active: win.visible && root.open
        onCleared: root.open = false
    }
    ```
  - *Pattern B (Full-screen backdrop)*: For modals (`Launcher`, `ThemeSwitcher`, `ClipboardManager`):
    A full-screen transparent `PanelWindow` covering `anchors { top: true; bottom: true; left: true; right: true }` with a background `MouseArea` that closes on click, and an inner card `MouseArea` that swallows clicks.

### 3.4. Cooldown Pattern for Outside-Click Reopening
When an outside click dismisses a popup, that same click must **not** immediately re-trigger the bar button or toggle hotkey. Always implement a ~350ms cooldown:
```qml
property double lastClosed: 0

function toggle() {
    if (open) {
        open = false;
    } else if (Date.now() - lastClosed > 350) {
        open = true;
    }
}

onOpenChanged: {
    if (!open) lastClosed = Date.now();
}
```

### 3.5. Smooth Slide Animations vs. Window Visibility
When animating a window off-screen (e.g. `Calculator` sliding right or `WallpaperSwitcher` sliding up):
> **CRITICAL**: The `PanelWindow.visible` property must remain `true` until the QML slide-out animation completes. Never hide the window immediately, or the exit animation will be cut off!
```qml
// Correct: Keep visible while opening OR while still animating off-screen
visible: Hyprland.focusedMonitor?.name === modelData.name
         && (root.open || card.x < win.width - 1)
```

---

## 4. Theming System & Fixed Contract (`Theme.qml`)

`Theme.qml` is a **Singleton** defining the visual appearance for the entire shell.

```qml
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // Surfaces
    readonly property color bar:      Qt.rgba(0x22/255, 0x2a/255, 0x30/255, 0.6) // translucent bar background
    readonly property color surface:  "#1a2125"   // opaque cards/panels
    readonly property color overlay:  "#3a4a55"   // selection, search fields, card borders
    readonly property color muted:    "#4a5568"   // dim labels, placeholders

    // Text
    readonly property color text:     "#c9d1d9"   // primary text

    // Workspaces
    readonly property color accent:     "#8FBC8F" // active workspace pill, highlights, cursor
    readonly property color accentText: "#1a2125" // high-contrast text on top of accent
    readonly property color inactive:   "#a8d8a8" // inactive workspace numbers

    // States
    readonly property color hover:    "#FFB74D"   // hovered buttons/elements
    readonly property color red:      "#E91E63"   // alerts, DND, critical notifications

    // Modules
    readonly property color clock:    "#FFB74D"
    readonly property color wifi:     "#4ECDC4"
    readonly property color bt:       "#b07cc6"
    readonly property color audio:    "#8FBC8F"

    // Font & Layout
    readonly property string fontName: "CaskaydiaMono Nerd Font Propo"
    readonly property int fontSize: 15
    readonly property int barHeight: 34
    readonly property string terminal: "kitty"
}
```

### Strict Rules for `Theme.qml`:
1. **Never rename, delete, or add properties** without updating the entire contract.
2. **Never name a property `on` + Capital letter** (e.g. `onAccent`, `onSurface`). QML interprets this as an unassigned signal handler and throws `Cannot assign a value to a signal`. Use `accentText` instead.
3. **Double-quoted hex strings**: All colors must use double quotes (e.g. `"#8FBC8F"`), except `bar` which uses `Qt.rgba(...)`. The theme switcher's regex parser relies on:
   ```regex
   property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"
   ```
4. **No trailing spaces** in `fontName`.

---

## 5. IPC Architecture & Keybindings

Quickshell listens for IPC calls via `IpcHandler` components. Hyprland (`~/.config/hypr/hyprland.lua`) triggers them using `qs ipc call <target> <method>`.

| Target | Method(s) | Hyprland Keybind | Function |
|---|---|---|---|
| `launcher` | `toggle()`, `open()`, `close()` | `SUPER + space` | Application search & launcher |
| `calculator` | `toggle()`, `open()`, `close()` | `SUPER + C` | Slide-in calculator flyout |
| `clipboard` | `toggle()`, `open()`, `close()` | `SUPER + V` | Cliphist clipboard manager |
| `themes` | `toggle()`, `open()`, `close()` | `SUPER + ALT + space` | Theme picker overlay |
| `lock` | `lock()` | `SUPER + L` | Wayland session lockscreen |
| `wallpapers` | `toggle()`, `open()`, `close()` | `SUPER + ALT + W` | Wallpaper carousel switcher |
| `calendar` | `toggle()`, `open()`, `close()` | Click on Bar Clock | Calendar popup above bar |
| Shell Reload | Process signal | `SUPER + R` | `pkill qs && qs` |

To test any IPC command directly in a terminal:
```bash
qs ipc call launcher toggle
qs ipc call calculator toggle
qs ipc call clipboard toggle
qs ipc call themes toggle
qs ipc call wallpapers toggle
qs ipc call calendar toggle
qs ipc call lock lock
```

---

## 6. Module Specifications

### 6.1. Status Bar (`bar/Bar.qml`)
- **Position**: Anchored to bottom (`anchors { bottom: true; left: true; right: true }`), height `Theme.barHeight`.
- **Left (Workspaces)**:
  - Fixed 5-workspace repeater (`model: 5`).
  - Active detection via `Hyprland.focusedWorkspace?.id === wsId`.
  - Click to switch (`Hyprland.dispatch("workspace " + ws.wsId)`), scroll to cycle workspaces.
- **Center (Clock)**:
  - `SystemClock` precision: seconds.
  - Left click toggles `CalendarState.toggle()`.
  - Right click toggles between short (`hh:mm AP`) and long format (`dddd, MMMM d, yyyy (hh:mm:ss AP)`).
- **Right (System Modules & TUI Launchers)**:
  - Reusable `BarButton` component with glyph, hover color, left/right clicks, and scroll wheel support.
  - **Bluetooth**: Glyph reflects state (`󰂲` off, `󰂱` connected, `󰂰` idle). Click spawns `bluetui` in Kitty.
  - **Wi-Fi**: Polls `/sys/class/net/wl*/operstate` via `Process` every 3s (avoids heavy network daemons). Click spawns `impala` in Kitty.
  - **Audio**: Uses `Quickshell.Services.Pipewire` (`PwObjectTracker`). Scroll changes volume (+/- 5%), right click toggles mute, left click spawns `wiremix` in Kitty.
  - **Notifications**: Glyph reflects DND state (`󰂛` vs `󰂚`). Turns `Theme.red` if `Notifs.count > 0`. Left click toggles Notification Center, right click toggles DND.

### 6.2. Application Launcher (`launcher/Launcher.qml`)
- **Data Source**: `DesktopEntries.applications.values` (`Quickshell.Widgets`).
- **Filtering & Search**:
  - Strips entries where `noDisplay == true`.
  - Prefix matching gets top priority (score 0), substring match in name (score 1), generic name match (score 2).
  - Alphabetical secondary sort.
- **Grid**: 4 columns (`cellWidth: width / 4`, `cellHeight: 112`), `IconImage` resolving `Quickshell.iconPath(...)`.
- **Execution**: Respects `entry.runInTerminal` (spawns with `Theme.terminal -e`) or native `entry.execute()`.

### 6.3. Clipboard Manager (`clipboard/ClipboardManager.qml`)
- **Dependencies**: `wl-clipboard` (`wl-paste`, `wl-copy`) and `cliphist`.
- **Background Watchers**: Runs `wl-paste --watch cliphist store` for both text and image MIME types.
- **Actions**:
  - `Enter`: Decodes entry ID via `cliphist decode "$id" | wl-copy` and closes.
  - `Ctrl + D` or `×` button: Calls `cliphist delete`.
  - "Clear all" button: Calls `cliphist wipe`.
  - Detects binary data images and displays image glyph (`󰋩`).

### 6.4. Calculator (`calculator/Calculator.qml`)
- **Position**: Slides in from the right edge of the screen (`x: root.open ? 0 : win.width`).
- **Internal Engine**:
  - Supports basic operations (`+`, `−`, `×`, `÷`), chaining (`1 + 2 + 3`), percentages, and arbitrary precision via `fmt()` (up to 12 significant digits).
  - Full keyboard mapping: 0-9, decimal point, operators, Enter/Equal, Backspace, Delete/C for clear, Escape to dismiss.

### 6.5. Calendar (`calendar/CalendarState.qml` & `CalendarPopup.qml`)
- **State Singleton**: `CalendarState.qml` holds `viewYear`, `viewMonth`, `open`, and cooldown timer.
- **Popup UI**:
  - Anchored at bottom center directly above the bar clock (`margins { bottom: Theme.barHeight + 8 }`).
  - First day of week configurable (`property int firstDay: 1` -> Monday).
  - 42-day grid (6 rows × 7 columns) calculating dynamic day offset. Highlights today in `Theme.accent`.
  - Header with `‹` and `›` month shifting, click on month name jumps to today.
  - Keyboard navigation: Left/Right (months), Up/Down (years), `T` or `Home` (today), Escape (close).

### 6.6. Notifications (`notifications/`)
- **`Notifs.qml`**: Central notification daemon singleton using `NotificationServer`.
  - `keepOnReload: true`, supports actions and bodies.
  - Manages DND state, unread count, and popups queue.
- **`NotificationPopups.qml`**: Floating toast stack in top-right corner.
  - Toasts auto-dismiss after `expireTimeout` (or 6s default).
  - **Critical urgency notifications do not auto-dismiss**.
  - Hovering a toast pauses its auto-dismiss timer (`HoverHandler`).
- **`NotificationCenter.qml`**: Slide-out tray anchored bottom-right above the bar.
  - Lists historical notifications newest first.
  - Action buttons (`extraActions`), DND toggle, Clear All.

### 6.7. Theme Switcher (`switcher/ThemeSwitcher.qml`)
- **Theme Location**: `~/themes/<ThemeName>/`.
- **Theme Folder Contents**:
  - `Theme.qml`: Quickshell colors.
  - `theme.conf`: Kitty terminal colors.
  - `border.lua`: Hyprland active window border configuration.
- **Atomic 3-Step Apply Sequence**:
  1. Copies `theme.conf` -> `~/.config/kitty/theme.conf` and signals `pkill -USR1 kitty`.
  2. Copies `border.lua` -> `~/.config/hypr/theme.lua` and applies via `hyprctl eval "$(cat ~/.config/hypr/theme.lua)"`.
  3. Copies `Theme.qml` -> `~/.config/quickshell/Theme.qml` (Quickshell hot-reloads itself automatically).
- **UI**: Shows color swatches parsed from each theme's QML code. Number keys 1-9 immediately apply corresponding theme.

### 6.8. Wallpaper Switcher (`wallpaper/WallpaperSwitcher.qml`)
- **Directory**: `~/Pics/Walls` (supports `.jpg`, `.jpeg`, `.png`, `.webp`).
- **State Persistence**: Saved to `~/.local/state/quickshell-wallpaper`.
- **Dual Mode**:
  - **Native Quickshell Renderer** (default, `setCommand: ""`): Draws the wallpaper itself using a `PanelWindow` on `WlrLayer.Background` with an asynchronous cross-fading `Image`.
  - **External Tool** (`setCommand` non-empty): Executes external commands such as `swww`, `awww`, or `swaybg`.
- **Picker UI**: Slides down from the top edge with horizontal thumbnail previews and smooth mouse wheel / keyboard scrolling (`H`/`L` or Left/Right).

### 6.9. Session Lockscreen (`lock/Lock.qml`)
- **Protocol**: Wayland `ext-session-lock` (`WlSessionLock` & `WlSessionLockSurface`).
- **PAM Integration**: Uses `Quickshell.Services.Pam` (`PamContext`) pointing to local configuration `lock/pam.d/password`.
- **UI**: Large clock, date, animated password dot indicator, status message display ("Wrong password", "Too many attempts").
- **Security**: Resets password string on unlock, aborts PAM context on exit.

---

## 7. Developer & AI Extension Playbook

When an AI agent or developer is asked to add a new feature, widget, or module, follow these standardized patterns:

### 7.1. Adding a New Popup/Module
1. **Create module directory**: `~/.config/quickshell/<module_name>/`.
2. **Implement QML component**:
   - Wrap in `Scope { id: root ... }`.
   - Add `property bool open: false`.
   - Add `IpcHandler`:
     ```qml
     IpcHandler {
         target: "<module_name>"
         function toggle(): void { root.open = !root.open; }
         function open(): void   { root.open = true; }
         function close(): void  { root.open = false; }
     }
     ```
   - Use `Variants { model: Quickshell.screens; PanelWindow { ... } }`.
   - Use `Theme.*` properties for all styling (never hardcode arbitrary hex colors).
3. **Register in `shell.qml`**:
   - Add `import qs.<module_name>` at the top.
   - Instantiate `<ModuleName> {}` inside `ShellRoot`.
4. **Bind in Hyprland (`~/.config/hypr/hyprland.lua`)**:
   - Add `hl.bind(mainMod .. " + <Key>", hl.dsp.exec_cmd("qs ipc call <module_name> toggle"))`.

### 7.2. Adding a Bar Widget
1. Open `bar/Bar.qml`.
2. Determine placement (Left for navigation/workspaces, Center for time/date, Right for system status/toggles).
3. Use `BarButton`:
   ```qml
   BarButton {
       fg: Theme.<color_property>
       glyph: "󰌌"
       onLeftClicked: ...
       onRightClicked: ...
   }
   ```
4. If the widget launches a CLI or TUI tool, use the built-in helper:
   ```qml
   root.tui("Title", "command_name")
   // Executes: kitty --class tui-command_name --title Title -e command_name
   ```

### 7.3. Running Shell Commands & Reading State
- **Detached One-Shot**: Use `Quickshell.execDetached(["command", "arg1", ...])`.
- **Synchronous / Streaming Output**: Use `Process` with `StdioCollector`:
  ```qml
  Process {
      id: proc
      command: ["sh", "-c", "echo hello"]
      stdout: StdioCollector {
          onStreamFinished: console.log(text.trim())
      }
  }
  ```
- **Environment Variables**: Access via `Quickshell.env("VAR_NAME")` (e.g. `Quickshell.env("HOME")`).

---

## 8. Common Pitfalls & Anti-Patterns

| Anti-Pattern | Why it fails | Correct Pattern |
|---|---|---|
| `property color onAccent: "#fff"` | QML interprets `on<Capital>` as a signal handler; crashes on startup. | Use `accentText` or `surfaceText`. |
| `visible: root.open` on animated windows | Immediately destroys/unmaps the Wayland surface; exit animation never plays. | Keep `visible` true until position reaches hidden boundary (`(root.open \|\| card.x < win.width)`). |
| Hardcoding `~/` in process commands | QML does not expand `~` in file paths. | Use `Quickshell.env("HOME") + "/path"`. |
| Single quotes or missing quotes in `Theme.qml` | Breaks regex parsing in `ThemeSwitcher.qml` when generating swatches. | `readonly property color key: "#123456"`. |
| Omitting outside-click cooldown | Clicking the bar toggle when popup is open immediately reopens it. | Use `Date.now() - lastClosed > 350` cooldown. |
| Missing `Variants` for windows | Window only appears on the primary/first monitor detected. | Always wrap `PanelWindow` in `Variants { model: Quickshell.screens }`. |

---

## 9. Verification & Debugging

- **Check Quickshell syntax / run in foreground**:
  ```bash
  # In a terminal, stop the background instance and run foreground:
  pkill qs
  qs
  ```
- **Inspect IPC endpoints**:
  ```bash
  qs ipc list
  ```
- **Trigger reload**:
  ```bash
  # Touching Theme.qml triggers automatic reload:
  touch ~/.config/quickshell/Theme.qml
  # Or force-restart:
  pkill qs && qs
  ```
