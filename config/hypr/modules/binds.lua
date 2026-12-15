---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER"

local terminal = "kitty"
local menu = "qs ipc call launcher toggle"
local fileManager = "nautilus"

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + W", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("qs ipc call bar cycle"))

hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("qs ipc call calculator toggle"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mainMod .. " + ALT + space", hl.dsp.exec_cmd("qs ipc call themes toggle"))

hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("pkill qs && qs"))
hl.bind(mainMod .. " + ALT + L", hl.dsp.exec_cmd("qs ipc call lock lock"))
hl.bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd("qs ipc call wallpapers toggle"))
hl.bind(mainMod .. " + Y", hl.dsp.exec_cmd("qs ipc call ytdl toggle"))

hl.bind("PRINT", hl.dsp.exec_cmd("hyprshot -m region"))
hl.bind("F1", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("qs ipc call prayer toggle"))

hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

for i = 1, 10 do
	local key = i % 10
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.gesture({ fingers = 2, direction = "vertical", action = "workspace" })
hl.gesture({ fingers = 3, direction = "down", mods = "ALT", action = "close" })
hl.gesture({ fingers = 3, direction = "up", mods = "SUPER", scale = 1.5, action = "fullscreen" })
hl.gesture({ fingers = 3, direction = "left", scale = 1.5, action = "float" })
