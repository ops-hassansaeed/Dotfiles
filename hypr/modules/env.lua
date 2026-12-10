-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- Wayland / XDG basics
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Qt (Quickshell, Qt6 apps)
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")

-- GTK
hl.env("GDK_BACKEND", "wayland,x11,*")

-- SDL (games / media apps)
hl.env("SDL_VIDEODRIVER", "wayland")

-- Clutter (GNOME-based apps)
hl.env("CLUTTER_BACKEND", "wayland")

-- Cursor theme (synced with gsettings capitaine-cursors-light @ 24)
hl.env("XCURSOR_THEME", "capitaine-cursors-light")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "capitaine-cursors-light")
hl.env("HYPRCURSOR_SIZE", "24")

-- Icon theme (WhiteSur-dark — used by Quickshell launcher, notifications, etc.)
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QS_ICON_THEME", "Papirus")

-- Dark mode hint for portals / apps
hl.env("GTK_THEME_VARIANT", "dark")

-- Electron / CEF apps (VS Code, Discord, etc.)
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- Mozilla (Firefox / Thunderbird) — native Wayland
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("MOZ_DBUS_REMOTE", "1")

-- Input method (uncomment if using fcitx5 or ibus)
-- hl.env("QT_IM_MODULE", "fcitx")
-- hl.env("GTK_IM_MODULE", "fcitx")
-- hl.env("XMODIFIERS", "@im=fcitx")
-- hl.env("SDL_IM_MODULE", "fcitx")
