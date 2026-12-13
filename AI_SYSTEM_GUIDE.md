# System Architecture & AI Developer Guide

> **Purpose**: Complete technical reference for AI coding agents and developers to understand this Arch Linux + Hyprland + Quickshell desktop environment and immediately build new modules, themes, keybindings, and integrations without breaking existing contracts.

---

## 1. System Overview & Stack

| Layer | Technology / Tool | Source / Config Location |
|---|---|---|
| **OS** | Arch Linux (`x86_64`, Linux Zen kernel) | `~/Dotfiles/install.sh` |
| **Display / Login** | SDDM + `qylock` (Qt6 / Quickshell themes) | `~/Dotfiles/qylock/` |
| **Compositor** | Hyprland (configured in **Lua** via `hyprconnect`) | `~/.config/hypr/hyprland.lua` & `modules/*.lua` |
| **Desktop Shell** | Quickshell `v0.3.2+` (QtQuick / QML + Wayland Layer Shell) | `~/.config/quickshell/shell.qml` |
| **Idle / Lock** | `hypridle` + Quickshell `WlSessionLock` (PAM) | `~/.config/hypr/hypridle.conf`, `~/.config/quickshell/lock/` |
| **Terminal** | Kitty (`JetBrainsMono Nerd Font Mono`, remote control enabled) | `~/.config/kitty/kitty.conf` |
| **Shell** | Zsh + Zinit + Powerlevel10k + `fzf` + `zoxide` + `eza` | `~/.zshrc`, `~/.p10k.zsh` |
| **Multiplexer** | Tmux (prefix `` ` ``, WASD pane nav, dynamic theme colors) | `~/.config/tmux/tmux.conf` |
| **Editor** | Neovim (LazyVim + live-reloading `quickshell_theme`) | `~/.config/nvim/` |
| **File Manager** | Nautilus (GTK4, live-synced CSS & Papirus folder icons) | `~/.config/gtk-4.0/gtk.css` |
| **Theme Repo** | 9 multi-app themes + `quickshell-theme-maker` skill | `~/themes/` |

### Design Philosophy
1. **Unified QML Desktop**: Replaces separate daemons (`swaync`/`dunst`/`mako`, `rofi`/`wofi`, `hyprlock`, `swww`/`swaybg`, etc.) with a single Quickshell runtime (`~/.config/quickshell/`).
2. **Lua-Driven Hyprland**: Hyprland configuration is written in Lua using `hyprconnect` (`hl.*` API), modularized across `~/.config/hypr/modules/*.lua`.
3. **Single IPC Pattern**: Quickshell modules expose `IpcHandler` endpoints invoked from Hyprland keybinds or CLI via `qs ipc call <target> <method>`.
4. **8-Target Synchronized Theming**: Picking a theme in Quickshell updates Quickshell, Kitty, Hyprland borders, Tmux, VSCodium, GTK4/Nautilus, Papirus folder icons, and Neovim simultaneously.

---

## 2. Directory & Repository Layout

### Home & XDG User Directories (`~/.config/user-dirs.dirs`)
- `~/Docs/` — Documents (`~/Docs/Brain/{Todo.md,Roadmap.md}` backs the Quickshell Brain HUD)
- `~/Pics/Walls/` — Wallpapers (`.jpg`, `.jpeg`, `.png`, `.webp`)
- `~/Movies/` — Video downloads (`YoutubeDownloader` MP4 output)
- `~/Music/` — Audio downloads (`YoutubeDownloader` MP3 output)
- `~/Downloads/`, `~/Projects/`
- `~/.local/bin/` — User binaries on `PATH` (includes `theme-switch`)
- `~/.local/state/` — Persistent shell state:
  - `quickshell-wallpaper` — Active wallpaper file path
  - `quickshell-prayer.json` — Prayer alarm schedule & enabled flags
- `~/Dotfiles/` — Dotfiles repository (`install.sh`, `config/` mirror of `~/.config`, `qylock/`)
- `~/themes/` — Theme repository (`Abstract-Black`, `Basileous-Dark`, `Crimson-Night`, `Everforest`, `Forest-Night`, `GreekNoir`, `Gruvbox`, `RosePine`, `Tokyo-night`, plus `.agents/skills/quickshell-theme-maker/`)

---

## 3. Hyprland Compositor (`~/.config/hypr/`)

Hyprland is driven by **`hyprconnect`** (`hyprconnect daemon` started on boot). Config files use Lua (`hl.*` globals with stubs at `/usr/share/hypr/stubs` configured in `.luarc.json`).

### File Structure
```text
~/.config/hypr/
├── hyprland.lua           # Root loader: requires all modules + ~/.config/hypr/theme
├── hypridle.conf          # Idle timeout (300s -> loginctl lock-session; lock_cmd = qs ipc call lock lock)
├── theme.lua              # Active/inactive border colors (overwritten by theme switcher)
└── modules/
    ├── env.lua            # Wayland/Qt/GTK/Cursor/Icon/Electron/Mozilla env vars
    ├── autostart.lua      # Startup processes (hl.on("hyprland.start", ...))
    ├── monitor.lua        # Output mode/position/scale (currently 1280x1024@75.03Hz, auto pos/scale)
    ├── looks.lua          # Gaps (in=5, out=13), border_size=1, rounding=4, dwindle, blur=false, anim=false
    ├── layers.lua         # allow_new_top_layers_over_existing_fullscreen = true
    ├── misc.lua           # force_default_wallpaper = -1, disable_hyprland_logo = false
    ├── input.lua          # US layout, follow_mouse = 1, natural_scroll = false, device overrides
    ├── binds.lua          # Keybindings and trackpad gestures
    └── windows.lua        # Window rules (TUI popups, Nautilus, portals, PiP, XWayland, imv/mpv, etc.)
```

### Autostart (`modules/autostart.lua`)
On `hyprland.start`:
- `qs` (Quickshell)
- `udiskie`
- `hypridle`
- `wl-paste --type text --watch cliphist store`
- `wl-paste --type image --watch cliphist store`
- `hyprctl setcursor capitaine-cursors-light 24`
- `/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1`
- `hyprconnect daemon`

### Key Environment Variables (`modules/env.lua`)
- `XDG_CURRENT_DESKTOP=Hyprland`, `XDG_SESSION_TYPE=wayland`, `XDG_SESSION_DESKTOP=Hyprland`
- `QT_QPA_PLATFORM="wayland;xcb"`, `QT_QPA_PLATFORMTHEME=qt6ct`, `QT_WAYLAND_DISABLE_WINDOWDECORATION=1`, `QT_AUTO_SCREEN_SCALE_FACTOR=1`
- `QS_ICON_THEME=Papirus`, `GTK_THEME_VARIANT=dark`
- `XCURSOR_THEME=capitaine-cursors-light`, `XCURSOR_SIZE=24`, `HYPRCURSOR_THEME=capitaine-cursors-light`, `HYPRCURSOR_SIZE=24`
- `ELECTRON_OZONE_PLATFORM_HINT=auto`, `MOZ_ENABLE_WAYLAND=1`, `MOZ_DBUS_REMOTE=1`

### Keybindings & Gestures (`modules/binds.lua`)
`mainMod = "SUPER"`

| Binding | Action |
|---|---|
| `SUPER + Return` | Launch `kitty` |
| `SUPER + W` | Close active window |
| `SUPER + F` | Launch `nautilus` |
| `SUPER + T` | Toggle floating window |
| `SUPER + space` | `qs ipc call launcher toggle` |
| `SUPER + C` | `qs ipc call calculator toggle` |
| `SUPER + V` | `qs ipc call clipboard toggle` |
| `SUPER + ALT + space` | `qs ipc call themes toggle` |
| `SUPER + ALT + L` | `qs ipc call lock lock` |
| `SUPER + ALT + W` | `qs ipc call wallpapers toggle` |
| `SUPER + Y` | `qs ipc call ytdl toggle` |
| `SUPER + P` | `qs ipc call prayer toggle` |
| `SUPER + R` | `pkill qs && qs` (reload shell) |
| `PRINT` | `hyprshot -m region` |
| `F1` | `hyprpicker -a` |
| `SUPER + Arrows` | Focus left/right/up/down |
| `SUPER + 1..0` / `SUPER + SHIFT + 1..0` | Focus / move window to workspace `1..10` |
| `SUPER + mouse_down/up` | Workspace `e+1` / `e-1` |
| `SUPER + LMB/RMB` | Drag / resize window |
| **Gestures** | 2-finger vertical: workspace; 3-finger + ALT down: close; 3-finger + SUPER up: fullscreen; 3-finger left: float |

### Notable Window Rules (`modules/windows.lua`)
- Floating & centered TUI popups launched from the bar:
  - `tui-impala` (`680x420`), `tui-bluetui` (`680x480`), `tui-wiremix` (`700x440`)
- Floating & centered apps/dialogs:
  - `org.gnome.Nautilus` (`950x620`), `modal = true`, file picker titles (`800x520`), XDG portals (`800x520`), `polkit-gnome-authentication-agent-1` (`480x260`), `imv`/`mpv` (`906x515`), Obsidian Settings/Plugins, `MainKt` (BLIP, borderless), Picture-in-Picture (`420x236`, pinned top-right).
- `xwayland = true`: distinct red border `rgb(fb4934) rgb(cc241d) 45deg`.
- `fullscreen = true`: `idle_inhibit = "fullscreen"`.

---

## 4. Quickshell Desktop Shell (`~/.config/quickshell/`)

### Entrypoint (`shell.qml`)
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
import qs.youtube
import qs.wallpaper
import qs.prayer
import qs.brain

ShellRoot {
    Bar {}
    NotificationPopups {}
    NotificationCenter {}
    Launcher {}
    Calculator {}
    ClipboardManager {}
    CalendarPopup {}
    ThemeSwitcher {}
    Lock {}
    WallpaperSwitcher {}
    YoutubeDownloader {}
    Prayer {}
    BrainWidgets {}
}
```

### Directory Structure
```text
~/.config/quickshell/
├── shell.qml
├── Theme.qml                          # Global Singleton theme contract
├── QUICKSHELL_SYSTEM_GUIDE.md         # Earlier spec (missing prayer, brain, youtube, sync scripts)
├── bar/Bar.qml
├── brain/
│   ├── BrainStore.qml                 # Singleton parsing/mutating ~/Docs/Brain/{Todo,Roadmap}.md
│   ├── BrainWidgets.qml               # Always-on desktop HUD (TodoCard, toggleable via IPC)
│   ├── CardShell.qml                  # Shared frosted card container
│   ├── HeaderIcon.qml                 # Header icon button component
│   ├── TodoCard.qml                   # To-Do card UI
│   └── RoadmapCard.qml                # Roadmap timeline card UI (reusable component)
├── calculator/Calculator.qml
├── calendar/
│   ├── CalendarState.qml              # Singleton state + toggle cooldown
│   └── CalendarPopup.qml
├── clipboard/ClipboardManager.qml
├── launcher/Launcher.qml
├── lock/
│   ├── Lock.qml
│   └── pam.d/password                 # Local PAM config for PamContext
├── notifications/
│   ├── Notifs.qml                     # Singleton NotificationServer
│   ├── NotificationItem.qml
│   ├── NotificationPopups.qml
│   └── NotificationCenter.qml
├── prayer/
│   ├── Prayer.qml                     # Prayer time alarm & settings UI
│   └── adhan.mp3                      # Default alarm audio played via mpv
├── switcher/
│   ├── ThemeSwitcher.qml              # Theme picker & orchestrator
│   ├── vscodium-sync.py               # Managed settings.json theme writer
│   ├── gtk-sync.py                    # GTK4 CSS & gsettings color-scheme sync
│   └── icon-sync.py                   # Papirus blue-folder SVG recolorer
├── wallpaper/WallpaperSwitcher.qml    # Picker + built-in WlrLayer.Background renderer
└── youtube/YoutubeDownloader.qml      # yt-dlp GUI overlay
```

### Core Framework Conventions
1. **Module Imports**: Child dirs are imported from `shell.qml` as `qs.<dir>`; child QML files import `qs` to access `Theme` (and `qs.notifications` / `qs.calendar` for cross-module singletons).
2. **Multi-Monitor `Variants`**: Wrap every `PanelWindow` in `Variants { model: Quickshell.screens; PanelWindow { required property var modelData; screen: modelData; ... } }`.
   - **Focused-monitor popups**: Gate `visible` with `Hyprland.focusedMonitor?.name === modelData.name && ...`.
   - **All-monitor surfaces**: `Bar` and `BrainWidgets` render on every screen.
3. **Layer & Focus Modes**:
   - `WlrLayer.Background`: Built-in wallpaper renderer.
   - `WlrLayer.Bottom` (or `WlrLayer.Top` when pinned): `BrainWidgets`.
   - `WlrLayer.Top`: `YoutubeDownloader` (`WlrKeyboardFocus.Exclusive`).
   - `WlrLayer.Overlay`: Modals/popups (`Launcher`, `ClipboardManager`, `ThemeSwitcher`, `WallpaperSwitcher` use `WlrKeyboardFocus.Exclusive`; `Calculator`, `CalendarPopup`, `NotificationCenter`, `Prayer` use `WlrKeyboardFocus.OnDemand`).
4. **Outside-Click Dismissal & Cooldown**:
   - Flyouts use `HyprlandFocusGrab { windows: [win]; active: win.visible && root.open; onCleared: root.open = false }`.
   - Full-screen modals use an anchor-filled `PanelWindow` with an outer `MouseArea` closing on click and an inner card `MouseArea` swallowing clicks.
   - Bar-toggled popups (`CalendarState`, `NotificationCenter`, `Prayer`) enforce a `350ms` `lastClosed` cooldown (`Date.now() - lastClosed > 350`) so clicking the bar button to dismiss does not immediately reopen the popup.
5. **Animated Exit Visibility**: Never bind `visible: root.open` on slide-animated windows; keep `visible` true until the card reaches its off-screen boundary (e.g. `root.open || card.x < win.width - 1`).
6. **Home Paths**: QML does not expand `~`; always use `Quickshell.env("HOME") + "/..."`.

### Complete IPC Endpoints (`qs ipc call <target> <method>`)

| Target | Methods | Trigger / Notes |
|---|---|---|
| `launcher` | `toggle`, `open`, `close` | `SUPER + space` |
| `calculator` | `toggle`, `open`, `close` | `SUPER + C` |
| `clipboard` | `toggle`, `open`, `close` | `SUPER + V` |
| `themes` | `toggle`, `open`, `close` | `SUPER + ALT + space` |
| `lock` | `lock` | `SUPER + ALT + L` & `hypridle` |
| `wallpapers` | `toggle`, `open`, `close` | `SUPER + ALT + W` |
| `calendar` | `toggle`, `open`, `close` | Left-click Bar clock |
| `notifications` | `toggle`, `open`, `close`, `clear`, `toggleDnd` | Bar bell icon (left: center, right: DND) |
| `ytdl` | `toggle`, `open`, `close`, `download(url)` | `SUPER + Y` |
| `prayer` | `toggle`, `open`, `close`, `stop`, `snooze`, `test` | `SUPER + P` |
| `brain` | `toggle`, `show`, `hide`, `pin`, `reload` | Always-on HUD (top-left) |

### Module Specifications

- **`bar/Bar.qml`**: Bottom bar (`Theme.barHeight = 34`), `Theme.bar` translucent background.
  - *Left*: Fixed 5 workspaces (`model: 5`), click/scroll via `Hyprland.dispatch`.
  - *Center*: `SystemClock` (seconds). Left-click toggles `CalendarState`; right-click toggles short (`hh:mm AP`) vs long date/time.
  - *Right*:
    - Bluetooth (`Quickshell.Bluetooth`): click opens `kitty --class tui-bluetui -e bluetui`.
    - Wi-Fi (polls `/sys/class/net/wl*/operstate` every 3s): click opens `kitty --class tui-impala -e impala`.
    - Audio (`Quickshell.Services.Pipewire`): scroll changes volume +/-5%, right-click mutes, left-click opens `kitty --class tui-wiremix -e wiremix`.
    - Notifications: left-click toggles `Notifs.toggleCenter()`, right-click toggles `Notifs.toggleDnd()`.
- **`launcher/Launcher.qml`**: `DesktopEntries.applications.values`, filters `noDisplay`, scores prefix > name > generic name, 4-column `IconImage` grid, respects `runInTerminal` using `Theme.terminal`.
- **`clipboard/ClipboardManager.qml`**: Queries `cliphist list`, copies via `cliphist decode "$1" | wl-copy`, deletes via `cliphist delete`, wipes via `cliphist wipe`. Relies on `wl-paste --watch cliphist store` from `autostart.lua`.
- **`calculator/Calculator.qml`**: Right-edge slide-in flyout supporting `+`, `-`, `*`, `/`, `%`, chaining, full keyboard input.
- **`calendar/`**: `CalendarState.qml` + `CalendarPopup.qml` 6x7 grid anchored above bar clock (`firstDay: 1` Monday), keyboard month/year navigation.
- **`notifications/`**: `Notifs.qml` (`NotificationServer` with `keepOnReload: true`), `NotificationPopups.qml` (top-right toasts, 6s default timeout, critical urgency persists, `HoverHandler` pauses timer), `NotificationCenter.qml` (bottom-right history tray + DND + Clear All).
- **`wallpaper/WallpaperSwitcher.qml`**: Scans `~/Pics/Walls`, saves chosen path to `~/.local/state/quickshell-wallpaper`. When `setCommand == ""` (default), renders wallpapers directly via `WlrLayer.Background` `PanelWindow` with cross-fading `Image`.
- **`lock/Lock.qml`**: Uses `WlSessionLock` + `PamContext` (`lock/pam.d/password`), blurs active wallpaper read from `~/.local/state/quickshell-wallpaper` as lock background.
- **`prayer/Prayer.qml`**:
  - Schedules 5 daily prayers (`Fajr`, `Dhuhr`, `Asr`, `Maghrib`, `Isha`), stored in 24h `"HH:mm"` in `~/.local/state/quickshell-prayer.json` and edited in 12h AM/PM format in the popup.
  - On match: plays `prayer/adhan.mp3` in a loop via `mpv --no-video --no-terminal --really-quiet`, fires `notify-send -u critical`, auto-stops after `maxRingSeconds` (120s), supports `Stop` and `Snooze` (5m).
- **`youtube/YoutubeDownloader.qml`**:
  - Downloads via `yt-dlp --newline --no-playlist` (no shell interpolation, safe `argv` array).
  - Modes: `video` (MP4 at `480p`/`720p`/`1080p` -> `~/Movies`) or `audio` (MP3 `-x --audio-quality 0` -> `~/Music`).
  - Supports `qs ipc call ytdl download "<url>"`.
- **`brain/` (`BrainStore.qml`, `BrainWidgets.qml`, `TodoCard.qml`, `RoadmapCard.qml`)**:
  - Watches & atomically mutates `~/Docs/Brain/Todo.md` and `~/Docs/Brain/Roadmap.md` (`FileView` + 4s fallback poll).
  - Top-left HUD (`348px` wide, `WlrLayer.Bottom`, toggleable pin to `WlrLayer.Top` via `brain pin` or header pin icon). Currently mounts `TodoCard`; `RoadmapCard` is implemented and ready to mount or embed.
  - **Todo Markdown syntax**: `##`/`###` sections, `- [ ]` / `- [/]` (active) / `- [x]` checkboxes, priorities `#urgent`/`#p1`/`[!]`/`!!`/`⏫` (red dot) and `#high`/`#p2`/`🔼` (hover dot), up to 3 inline `#tags`. Left-click toggles done; right-click cycles `todo -> active -> done`.
  - **Roadmap Markdown syntax**: `## Phase Title [status]` (explicit `[done]`, `[active]`, `[next]`, `[later]` or inferred from checkboxes), `- [ ]` / `- [/]` / `- [x]` milestones.

---

## 5. The 8-Target Synchronized Theming System

### `Theme.qml` Contract (`~/.config/quickshell/Theme.qml`)
Every theme in `~/themes/<Name>/Theme.qml` MUST declare the exact same properties:
- **Surfaces**: `bar` (`Qt.rgba(0xRR/255, 0xGG/255, 0xBB/255, 0.6)`), `surface`, `overlay`, `muted`
- **Text**: `text`
- **Workspaces**: `accent`, `accentText`, `inactive`
- **States**: `hover`, `red`
- **Modules**: `clock`, `wifi`, `bt`, `audio`
- **Font & Layout**: `fontName` (`"CaskaydiaMono Nerd Font Propo"`, no trailing space), `fontSize` (`15`), `barHeight` (`34`), `terminal` (`"kitty"`)

**Strict Rules**:
1. All color tokens except `bar` must be double-quoted hex strings (`"#[0-9a-fA-F]{6,8}"`) so `ThemeSwitcher.qml`, `gtk-sync.py`, `icon-sync.py`, `vscodium-sync.py`, and `tmux/colors.sh` regexes match.
2. Never name a property `on<Capital>` (e.g., `onAccent` crashes QML as a signal handler).
3. Never remove/rename tokens without updating all modules and sync scripts.

### Theme Folder Format (`~/themes/<ThemeName>/`)
Each theme folder contains 3 files:
1. `Theme.qml` — Quickshell singleton
2. `theme.conf` — Kitty colors (`foreground`, `background`, `selection_foreground`, `selection_background`, `cursor`, `cursor_text_color`, `url_color`, `active_border_color`, `inactive_border_color`, `color0`..`color15`)
3. `border.lua` — One-line Hyprland border config:
   ```lua
   hl.config({ general = { col = { active_border = "rgba(RRGGBBee)", inactive_border = "rgba(RRGGBBaa)" } } })
   ```

### Apply Pipeline (`switcher/ThemeSwitcher.qml`)
When a theme is selected in `ThemeSwitcher.qml` (keys `1`–`9`, Enter, or click), it runs in order:
1. **Kitty**: Copies `theme.conf` -> `~/.config/kitty/theme.conf` and runs `pkill -USR1 kitty`.
2. **Hyprland**: Copies `border.lua` -> `~/.config/hypr/theme.lua` and runs `hyprctl eval "$(cat ~/.config/hypr/theme.lua)"`.
3. **Quickshell**: Copies `Theme.qml` -> `~/.config/quickshell/Theme.qml` (Quickshell auto-reloads).
4. **Tmux**: Runs `~/.config/tmux/colors.sh ~/.config/quickshell/Theme.qml` -> generates `~/.config/tmux/colors.conf` (with WCAG contrast guards) and live-reloads active tmux sessions/clients.
5. **VSCodium**: Runs `python3 ~/.config/quickshell/switcher/vscodium-sync.py` -> safely rewrites only the `// >>> quickshell-theme ... // <<< quickshell-theme` block in VSCodium `settings.json` (native or Flatpak) using `Theme.qml` + Kitty ANSI colors, enforcing contrast ratios.
6. **GTK4 / Nautilus**: Runs `python3 ~/.config/quickshell/switcher/gtk-sync.py` -> writes `~/.config/gtk-4.0/gtk.css` (zero border-radius flat style, theme CSS variables), sets `gsettings set org.gnome.desktop.interface color-scheme prefer-dark|prefer-light`, and quits idle Nautilus if `nautilus-python` live-reload extension is absent.
7. **Papirus Icons**: Runs `python3 ~/.config/quickshell/switcher/icon-sync.py` -> recolors blue Papirus folder SVGs into `~/.local/share/icons/QS-Papirus-A` or `QS-Papirus-B` (alternating names to force GTK live icon refresh) and sets `gsettings set org.gnome.desktop.interface icon-theme`.
8. **Neovim (automatic watcher)**: `~/.config/nvim/lua/quickshell_theme.lua` watches `~/.config/kitty/` via `vim.uv.new_fs_event()` for `theme.conf` changes and live-reloads `:colorscheme quickshell_theme`.

> **Note**: The standalone CLI `~/.local/bin/theme-switch <name>` only symlinks `border.lua`, `theme.conf`, and `Theme.qml` (using lowercase `theme.qml` in its check, whereas `~/themes/*/` stores `Theme.qml`) and does not run the tmux/VSCodium/GTK4/Papirus sync scripts. Prefer `qs ipc call themes toggle` or running the sync pipeline directly.

### Theme Authoring Skill
`~/themes/.agents/skills/quickshell-theme-maker/` contains `SKILL.md`, `references/{formats.md,token-mapping.md}`, `assets/palettes/`, and `scripts/{make_theme.py,validate_theme.py}` for generating and contrast-checking new themes from a palette JSON.

---

## 6. Terminal, Shell, Multiplexer, Editor & Display Manager

- **Zsh (`~/.zshrc`, `~/.p10k.zsh`)**:
  - Plugin manager: **Zinit** (`~/.local/share/zinit/zinit.git`).
  - Theme: `romkatv/powerlevel10k`.
  - Plugins: `zsh-syntax-highlighting`, `zsh-completions`, `zsh-autosuggestions`, `Aloxaf/fzf-tab`.
  - OMZ snippets: `git` (lib + plugin), `sudo`, `archlinux`, `aws`, `kubectl`, `kubectx`, `command-not-found`.
  - Aliases: `ls='eza -lh --icons --sort type'`, `la='eza -alh --icons --sort type'`, `vim='nvim'`, `c='clear'`.
  - Integrations: `fzf --zsh`, `zoxide init --cmd cd zsh`, `PATH="$HOME/.local/bin:$PATH"`.
- **Kitty (`~/.config/kitty/kitty.conf`)**:
  - `JetBrainsMono Nerd Font Mono` (13.0, cell height 110%, width 95%), beam cursor, `window_padding_width 14`, `hide_window_decorations yes`, top slanted powerline tab bar (`tab_bar_min_tabs 2`), `allow_remote_control yes`, `listen_on unix:/tmp/kitty`, `include theme.conf`.
- **Tmux (`~/.config/tmux/tmux.conf`)**:
  - True color (`*:RGB`), `escape-time 0`, `mouse on`, `base-index 1`, `status-position top`, `default-shell /usr/bin/zsh`.
  - Prefix: `` ` ``. Pane navigation: `w`/`a`/`s`/`d`.
  - Sources `~/.config/tmux/colors.conf` (generated by `colors.sh`).
- **Neovim (`~/.config/nvim/`)**:
  - LazyVim starter + `lua/plugins/theme.lua` setting `colorscheme = "quickshell_theme"`.
- **Fastfetch (`~/.config/fastfetch/config.jsonc`)**:
  - Custom `logo.txt`, displays `user@host`, `localip`, `cpu`, `memory`, color circles.
- **Qylock (`~/Dotfiles/qylock/`)**:
  - Scripts `sddm.sh` and `quickshell.sh` for installing SDDM / Quickshell lockscreen themes (includes `themes/pixel-munchlax` with `bg.mp4` and Qt5/Multimedia/GraphicalEffects QML shims).

---

## 7. AI Builder's Playbook

### A. Adding a New Quickshell Module
1. Create `~/.config/quickshell/<module>/MyModule.qml`.
2. Wrap in `Scope { id: root; property bool open: false; ... }`.
3. Add `IpcHandler { target: "<module>"; function toggle(): void { ... } function open(): void { ... } function close(): void { ... } }`.
4. Render UI inside `Variants { model: Quickshell.screens; PanelWindow { ... } }`.
   - Use `Hyprland.focusedMonitor?.name === modelData.name` for focused-monitor overlays.
   - Style exclusively with `Theme.*` tokens (never hardcode hex colors).
   - Use `HyprlandFocusGrab` (flyouts) or full-screen `MouseArea` backdrop (modals) + 350ms `lastClosed` cooldown if toggled from the bar.
5. Import `qs.<module>` and instantiate `MyModule {}` inside `ShellRoot` in `~/.config/quickshell/shell.qml`.
6. Optionally bind a shortcut in `~/.config/hypr/modules/binds.lua`:
   ```lua
   hl.bind(mainMod .. " + <Key>", hl.dsp.exec_cmd("qs ipc call <module> toggle"))
   ```
7. Reload and test: `pkill qs && qs` and `qs ipc call <module> toggle`.

### B. Adding a Floating TUI Tool to the Bar
1. In `bar/Bar.qml`, add a `BarButton` calling `root.tui("<Title>", "<binary>")` (which launches `kitty --class tui-<binary> --title <Title> -e <binary>`).
2. In `~/.config/hypr/modules/windows.lua`, add `{ name = "tui-<binary>", size = { W, H } }` to `tui_popups` so Hyprland floats and centers it automatically.

### C. Adding a New Theme
1. Prefer `~/themes/.agents/skills/quickshell-theme-maker/scripts/make_theme.py` + `validate_theme.py`, or create `~/themes/<Name>/{Theme.qml,theme.conf,border.lua}` matching the exact `Theme.qml` property contract.
2. Apply via `qs ipc call themes toggle` so all 8 targets (Kitty, Hyprland, Quickshell, Tmux, VSCodium, GTK4, Papirus, Neovim) sync together.

### D. Common Pitfalls
| Pitfall | Fix |
|---|---|
| Naming a `Theme.qml` property `on<Capital>` | Use `<name>Text` (e.g. `accentText`); `on*` is parsed as a QML signal handler. |
| `visible: root.open` on sliding windows | Keep `visible` true until the exit animation finishes (`root.open || card.x < win.width - 1`). |
| Using `~/` inside QML `Process` or `FileView` | Always expand via `Quickshell.env("HOME") + "/..."`. |
| Missing `Variants { model: Quickshell.screens }` | `PanelWindow` will only render on one monitor. |
| Single-quoted or unquoted hex in `Theme.qml` | Always use double quotes `"#RRGGBB"` so `ThemeSwitcher` and Python sync scripts parse it. |
| Editing `~/.config/tmux/colors.conf`, `gtk-4.0/gtk.css`, or VSCodium managed block by hand | Overwritten on next theme switch; edit the generators (`colors.sh`, `gtk-sync.py`, `vscodium-sync.py`) instead. |

### E. Verification & Debugging Commands
```bash
# Run Quickshell in foreground to see QML errors/logs
pkill qs && qs

# List active IPC targets and methods
qs ipc list

# Test an IPC call
qs ipc call <target> toggle

# Check Hyprland active clients/monitors/rules
hyprctl clients -j
hyprctl monitors -j
hyprctl reload
```
