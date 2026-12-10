-------------------
---- WINDOWS  ----
-------------------

---------------------------------------------------------------------
-- Suppress maximize requests from apps
---------------------------------------------------------------------

hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

---------------------------------------------------------------------
-- Fix some dragging issues with XWayland
---------------------------------------------------------------------

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

---------------------------------------------------------------------
-- Prevent idle/lock while a window is fullscreen
---------------------------------------------------------------------

hl.window_rule({
	name = "idle-inhibit-fullscreen",
	match = { fullscreen = true },
	idle_inhibit = "fullscreen",
})

---------------------------------------------------------------------
-- QuickShell Bar TUI Popups
-- Bar.qml launches: kitty --class tui-<cmd> --title <title> -e <cmd>
-- Floating popup panels centered on screen.
---------------------------------------------------------------------

local tui_popups = {
	{ name = "tui-impala", size = { 680, 420 } },
	{ name = "tui-bluetui", size = { 680, 480 } },
	{ name = "tui-wiremix", size = { 700, 440 } },
}

for _, popup in ipairs(tui_popups) do
	hl.window_rule({
		name = popup.name,
		match = { class = "^" .. popup.name .. "$" },
		float = true,
		size = popup.size,
		center = true,
	})
end

---------------------------------------------------------------------
-- File Manager
---------------------------------------------------------------------

hl.window_rule({
	name = "file-manager",
	match = { class = "^org\\.gnome\\.Nautilus$" },
	float = true,
	size = { 950, 620 },
	center = true,
})

---------------------------------------------------------------------
-- Dialogs / Modals — always float + center
---------------------------------------------------------------------

hl.window_rule({
	name = "modal-dialogs",
	match = { modal = true },
	float = true,
	center = true,
})

---------------------------------------------------------------------
-- XDG File Pickers / Portal & Save dialogs
---------------------------------------------------------------------

hl.window_rule({
	name = "file-picker",
	match = { title = "^(Open|Save|Select|Choose|Export|Import|Confirm|File Upload|Enter name of file).*$" },
	float = true,
	center = true,
	size = { 800, 520 },
})

hl.window_rule({
	name = "xdg-portal-dialogs",
	match = { class = "^([Xx]dg-desktop-portal-gtk|xdg-desktop-portal-hyprland)$" },
	float = true,
	center = true,
	size = { 800, 520 },
})

---------------------------------------------------------------------
-- Picture-in-Picture
---------------------------------------------------------------------

hl.window_rule({
	name = "pip",
	match = { title = "^([Pp]icture[- ]?[Ii]n[- ]?[Pp]icture)(.*)$" },
	float = true,
	pin = true,
	keep_aspect_ratio = true,
	size = { 420, 236 },
	move = { "monitor_w-window_w-12", 12 },
	no_shadow = true,
})

---------------------------------------------------------------------
-- Polkit Authentication Agent
---------------------------------------------------------------------

hl.window_rule({
	name = "polkit",
	match = { class = "^polkit-gnome-authentication-agent-1$" },
	float = true,
	center = true,
	stay_focused = true,
	size = { 480, 260 },
})

---------------------------------------------------------------------
-- XWayland windows — red border to tell them apart
---------------------------------------------------------------------

hl.window_rule({
	name = "xwayland-border",
	match = { xwayland = true },
	border_color = "rgb(fb4934) rgb(cc241d) 45deg",
})

---------------------------------------------------------------------
-- Hyprshot / Screenshot
---------------------------------------------------------------------

hl.window_rule({
	name = "hyprshot",
	match = { class = "^hyprshot$" },
	no_shadow = true,
	no_blur = true,
	no_anim = true,
})

---------------------------------------------------------------------
-- Quicklook (imv and mpv)
---------------------------------------------------------------------

hl.window_rule({
	name = "quicklook",
	match = { class = "^(imv|mpv)$" },
	float = true,
	center = true,
	size = { 906, 515 },
})

---------------------------------------------------------------------
-- Obsidian
---------------------------------------------------------------------

hl.window_rule({
	name = "obsidian",
	match = {
		class = "^obsidian$",
		title = "^(Settings|Community plugins) - .*$",
	},
	float = true,
	center = true,
})

---------------------------------------------------------------------
-- BLIP
---------------------------------------------------------------------

hl.window_rule({
	name = "blip",
	match = { class = "^MainKt$" },
	float = true,
	center = true,
	border_size = 0,
})
