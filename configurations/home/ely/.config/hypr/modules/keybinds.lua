--------------------
-- KEYBINDINGS
--------------------

local terminal = "kitty"
local fileManager = "dolphin"
local mainMod = "SUPER"
local monitor_workspaces = require("modules.monitor_workspaces")

-- Apps
hl.bind(
	mainMod .. " + D",
	hl.dsp.exec_cmd("qs ipc call shell toggleLauncher"),
	{ description = "Apps: Open launcher" }
)
hl.bind(mainMod .. " + return", hl.dsp.exec_cmd(terminal), { description = "Apps: Open terminal" })
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.close(), { description = "Windows: Close window" })
hl.bind(mainMod .. " + SHIFT + ESCAPE", hl.dsp.exec_cmd("uwsm stop"), { description = "System: Exit Hyprland" })
hl.bind(
	mainMod .. " + M",
	hl.dsp.exec_cmd("qs ipc call shell toggleLogout"),
	{ description = "System: Open session menu" }
)
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager), { description = "Apps: Open file manager" })
hl.bind(
	mainMod .. " + V",
	hl.dsp.window.float({ action = "toggle" }),
	{ description = "Windows: Toggle floating window" }
)
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"), { description = "Windows: Toggle split" }) -- dwindle only
-- hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(menu))
hl.bind(
	mainMod .. " + F",
	hl.dsp.window.fullscreen({ mode = "maximized" }),
	{ description = "Windows: Maximize window" }
)
hl.bind(
	mainMod .. " + SHIFT + F",
	hl.dsp.window.fullscreen({ mode = "fullscreen" }),
	{ description = "Windows: Toggle fullscreen" }
)
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo(), { description = "Windows: Toggle pseudo mode" })
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.window.pin(), { description = "Windows: Pin floating window" })
hl.bind(
	mainMod .. " + B",
	hl.dsp.exec_cmd("qs ipc call shell toggleBrowserChooser"),
	{ description = "Apps: Choose browser / Firefox profile" }
)
hl.bind(
	mainMod .. " + T",
	hl.dsp.exec_cmd(terminal .. " --class btop-float -e btop"),
	{ description = "System: Open resource monitor" }
)
hl.bind(
	mainMod .. " + SHIFT + V",
	hl.dsp.exec_cmd("qs ipc call shell toggleClipboardHistory"),
	{ description = "QuickShell: Open clipboard history" }
)
hl.bind(
	mainMod .. " + H",
	hl.dsp.exec_cmd("qs ipc call shell toggleKeybindCheatsheet"),
	{ description = "QuickShell: Open shortcut cheatsheet" }
)
hl.bind(
	mainMod .. " + O",
	hl.dsp.exec_cmd("qs ipc call shell toggleShortcutHub"),
	{ description = "QuickShell: Open shortcut hub" }
)
hl.bind(
	mainMod .. " + N",
	hl.dsp.exec_cmd("qs ipc call shell toggleDoNotDisturb"),
	{ description = "QuickShell: Toggle Do Not Disturb" }
)
hl.bind(
	mainMod .. " + SHIFT + C",
	hl.dsp.exec_cmd("qs ipc call shell toggleCaffeine"),
	{ description = "QuickShell: Keep awake on/off (Caffeine)" }
)
hl.bind(
	mainMod .. " + comma",
	hl.dsp.exec_cmd("qs ipc call shell toggleSettings"),
	{ description = "QuickShell: Open settings" }
)
hl.bind(
	mainMod .. " + SHIFT + A",
	hl.dsp.exec_cmd("qs ipc call shell toggleLeftSidebar"),
	{ description = "QuickShell: Toggle AI sidebar" }
)

-- Focus
hl.bind(
	mainMod .. " + left",
	hl.dsp.focus({ direction = "left" }),
	{ description = "Windows: Focus window to the left" }
)
hl.bind(
	mainMod .. " + right",
	hl.dsp.focus({ direction = "right" }),
	{ description = "Windows: Focus window to the right" }
)
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }), { description = "Windows: Focus window above" })
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }), { description = "Windows: Focus window below" })

-- Swap with the neighbor in that direction
for _, d in ipairs({ { "left", "left" }, { "right", "right" }, { "up", "above" }, { "down", "below" } }) do
	hl.bind(
		mainMod .. " + CTRL + " .. d[1],
		hl.dsp.window.swap({ direction = d[1] }),
		{ description = "Windows: Swap with window " .. (d[1] == d[2] and "to the " .. d[1] or d[2]) }
	)
end

-- Resize
hl.bind(
	"SUPER + SHIFT + RIGHT",
	hl.dsp.window.resize({ x = 30, y = 0, relative = true }),
	{ repeating = true, description = "Windows: Increase width" }
)
hl.bind(
	"SUPER + SHIFT + LEFT",
	hl.dsp.window.resize({ x = -30, y = 0, relative = true }),
	{ repeating = true, description = "Windows: Decrease width" }
)
hl.bind(
	"SUPER + SHIFT + DOWN",
	hl.dsp.window.resize({ x = 0, y = 30, relative = true }),
	{ repeating = true, description = "Windows: Increase height" }
)
hl.bind(
	"SUPER + SHIFT + UP",
	hl.dsp.window.resize({ x = 0, y = -30, relative = true }),
	{ repeating = true, description = "Windows: Decrease height" }
)

-- Workspaces (1..10 per independent monitor: 1..10 on primary, 11..20 on 2nd, etc.)
for i = 1, 10 do
	local key = i % 10 -- 10 → tecla 0
	hl.bind(
		mainMod .. " + " .. key,
		function()
			hl.dispatch(hl.dsp.focus({ workspace = monitor_workspaces.workspace_for(i) }))
		end,
		{ description = "Workspaces: Go to workspace " .. i }
	)
	hl.bind(
		mainMod .. " + SHIFT + " .. key,
		function()
			hl.dispatch(hl.dsp.window.move({ workspace = monitor_workspaces.workspace_for(i) }))
		end,
		{ description = "Workspaces: Move window to workspace " .. i }
	)
end

-- Switch to the previously active workspace (code:49 = key below Esc on both US altgr-intl and ABNT2)
hl.bind(mainMod .. " + code:49", function()
	local last = hl.get_last_workspace()
	if last and last.id then
		hl.dispatch(hl.dsp.focus({ workspace = last.id }))
	end
end, { description = "Workspaces: Switch to last workspace" })

-- Scroll entre workspaces ocupados do monitor atual (pula vazios)
hl.bind(
	mainMod .. " + mouse_down",
	hl.dsp.focus({ workspace = "m+1" }),
	{ description = "Workspaces: Next occupied workspace on monitor" }
)
hl.bind(
	mainMod .. " + mouse_up",
	hl.dsp.focus({ workspace = "m-1" }),
	{ description = "Workspaces: Previous occupied workspace on monitor" }
)

-- Mover/redimensionar com mouse
hl.bind(
	mainMod .. " + mouse:272",
	hl.dsp.window.drag(),
	{ mouse = true, description = "Windows: Move window with the mouse" }
)
hl.bind(
	mainMod .. " + mouse:273",
	hl.dsp.window.resize(),
	{ mouse = true, description = "Windows: Resize window with the mouse" }
)

-- Teclas FN
hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("qs ipc call shell increaseVolume"),
	{ locked = true, repeating = true, description = "Audio: Increase system volume" }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("qs ipc call shell decreaseVolume"),
	{ locked = true, repeating = true, description = "Audio: Decrease system volume" }
)
hl.bind(
	"SHIFT + XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("qs ipc call shell increaseMediaVolume"),
	{ locked = true, repeating = true, description = "Media: Increase track volume" }
)
hl.bind(
	"SHIFT + XF86AudioLowerVolume",
	hl.dsp.exec_cmd("qs ipc call shell decreaseMediaVolume"),
	{ locked = true, repeating = true, description = "Media: Decrease track volume" }
)
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("qs ipc call shell toggleMute"),
	{ locked = true, description = "Audio: Toggle system mute" }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, description = "Audio: Mute or unmute microphone" }
)
hl.bind(
	"XF86MonBrightnessUp",
	hl.dsp.exec_cmd("qs ipc call shell increaseBrightness"),
	{ locked = true, repeating = true, description = "Display: Increase brightness" }
)
hl.bind(
	"XF86MonBrightnessDown",
	hl.dsp.exec_cmd("qs ipc call shell decreaseBrightness"),
	{ locked = true, repeating = true, description = "Display: Decrease brightness" }
)
hl.bind(
	"XF86AudioNext",
	hl.dsp.exec_cmd("qs ipc call shell mediaNext"),
	{ locked = true, description = "Media: Next track" }
)
hl.bind(
	"XF86AudioPause",
	hl.dsp.exec_cmd("qs ipc call shell mediaPlayPause"),
	{ locked = true, description = "Media: Play or pause" }
)
hl.bind(
	"XF86AudioPlay",
	hl.dsp.exec_cmd("qs ipc call shell mediaPlayPause"),
	{ locked = true, description = "Media: Play or pause" }
)
hl.bind(
	"XF86AudioPrev",
	hl.dsp.exec_cmd("qs ipc call shell mediaPrevious"),
	{ locked = true, description = "Media: Previous track" }
)

-- Screenshots via QuickShell
hl.bind(
	mainMod .. " + SHIFT + S",
	hl.dsp.exec_cmd("qs ipc call shell screenshotRegion"),
	{ description = "QuickShell: Capture screen region" }
)
hl.bind(
	mainMod .. " + S",
	hl.dsp.exec_cmd("qs ipc call shell screenshotWindow"),
	{ description = "QuickShell: Capture window" }
)

-- Lockscreen
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"), { description = "System: Lock session" })

-- Wallpaper
hl.bind(
	mainMod .. " + W",
	hl.dsp.exec_cmd("qs ipc call shell toggleWallpaper"),
	{ description = "QuickShell: Choose wallpaper" }
)

hl.bind(
	mainMod .. " + SHIFT + W",
	hl.dsp.exec_cmd("qs ipc call shell toggleWallhaven"),
	{ description = "QuickShell: Search wallpapers online" }
)

-- Presentation zoom (cursor.zoom_factor)
local function adjust_zoom(delta)
	local cur = tonumber(hl.get_config("cursor.zoom_factor")) or 1.0
	local next_zoom = math.max(1.0, math.min(5.0, cur + delta))
	hl.config({ cursor = { zoom_factor = next_zoom } })
end

hl.bind(
	mainMod .. " + CTRL + mouse_up",
	function()
		adjust_zoom(0.5)
	end,
	{ description = "Display: Zoom in at cursor" }
)
hl.bind(
	mainMod .. " + CTRL + mouse_down",
	function()
		adjust_zoom(-0.5)
	end,
	{ description = "Display: Zoom out at cursor" }
)
hl.bind(
	mainMod .. " + CTRL + 0",
	function()
		hl.config({ cursor = { zoom_factor = 1.0 } })
	end,
	{ description = "Display: Reset cursor zoom" }
)

-- Scratchpad — special workspace shown on top of the current one.
hl.bind(
	mainMod .. " + TAB",
	hl.dsp.workspace.toggle_special("scratch"),
	{ description = "Workspaces: Toggle scratchpad" }
)
hl.bind(mainMod .. " + SHIFT + TAB", function()
	local win = hl.get_active_window()
	if not win then
		return
	end
	if win.workspace and win.workspace.special then
		local mon = hl.get_active_monitor()
		local ws = (mon and mon.active_workspace) or hl.get_active_workspace()
		if ws and not ws.special then
			hl.dispatch(hl.dsp.window.move({ workspace = ws.id }))
		end
	else
		hl.dispatch(hl.dsp.window.move({ workspace = "special:scratch" }))
	end
end, { description = "Workspaces: Send window to/from scratchpad" })
