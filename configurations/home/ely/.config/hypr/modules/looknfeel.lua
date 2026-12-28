local colors = require("modules.colors")
local power = require("modules.power")
-- Geometry and effects of the active visual style (see modules/style.lua)
local style = require("modules.style")

-- eco = laptop in the balanced or power-saver profile (see modules/power.lua);
-- power.saver = power-saver only, which also turns animations off
local eco = power.eco
local animate = style.animations and not power.saver

--------------------
-- LOOK AND FEEL
--------------------

hl.gesture({
	fingers = 3,
	direction = "swipe",
	action = "move",
})
hl.gesture({
	fingers = 3,
	direction = "pinch",
	action = "fullscreen",
})
hl.gesture({
	fingers = 4,
	direction = "horizontal",
	action = "workspace",
})

hl.config({
	general = {
		gaps_in = style.gaps_in,
		gaps_out = style.gaps_out,
		gaps_workspaces = style.gaps_workspaces,

		border_size = style.border_size,

		resize_on_border = false,
		col = {
			active_border = colors[style.active_border],
			inactive_border = colors[style.inactive_border],
		},
		allow_tearing = not eco,
		layout = "dwindle",
	},

	render = {
		cm_auto_hdr = false,
	},

	decoration = {
		rounding = style.rounding,
		rounding_power = style.rounding_power,
		active_opacity = 1,
		inactive_opacity = eco and 1 or style.inactive_opacity,
		fullscreen_opacity = 1,
		blur = {
			enabled = style.blur.enabled and not eco,
			size = style.blur.size,
			passes = style.blur.passes,
			popups = true,
			input_methods = true,
		},
		shadow = {
			enabled = style.shadow.enabled and not eco,
			range = style.shadow.range,
			render_power = style.shadow.render_power,
			color = style.shadow.color,
		},
		-- Dim
		dim_inactive = style.dim.enabled and not eco,
		dim_strength = style.dim.strength,
		dim_special = style.dim.special,
	},

	dwindle = {
		preserve_split = true,
		smart_split = false,
		smart_resizing = false,
	},

	animations = {
		enabled = animate,
	},

	binds = {
		hide_special_on_workspace_change = true,
	},

	misc = {
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
		vrr = eco and 0 or 1,
		mouse_move_enables_dpms = true,
		key_press_enables_dpms = true,
		animate_manual_resizes = false,
		animate_mouse_windowdragging = false,
		enable_swallow = false,
		on_focus_under_fullscreen = 2,
		allow_session_lock_restore = true,
		session_lock_xray = true,
		initial_workspace_tracking = 0,
		focus_on_activate = false,
		render_unfocused_fps = eco and 15 or 60,
		middle_click_paste = false,
	},
})

-- Frosted glass blur behind translucent Quickshell surfaces when blur is on.
-- ignore_alpha keeps fully transparent full-screen overlays from blurring.
if style.blur.enabled and not eco then
	hl.layer_rule({
		name = "quickshell-blur",
		match = { namespace = "^(quickshell|quickshell:.*|notifications|clipboard|osd|session)$" },
		blur = true,
		ignore_alpha = 0.2,
	})
end

--------------------
-- ANIMATIONS
--------------------

-- Curves
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1.0 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

-- Duration scaled by the style (speed = duration in deciseconds)
local function speed(value)
	return value * style.animation_scale
end

hl.animation({ leaf = "global", enabled = animate, speed = speed(10), bezier = "default" })
hl.animation({ leaf = "border", enabled = animate, speed = speed(5.39), bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = animate, speed = speed(4.79), bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = animate, speed = speed(4.1), bezier = "easeOutQuint", style = style.window_style })
hl.animation({ leaf = "windowsOut", enabled = animate, speed = speed(1.49), bezier = "linear", style = style.window_style })
hl.animation({ leaf = "fadeIn", enabled = animate, speed = speed(1.73), bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = animate, speed = speed(1.46), bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = animate, speed = speed(3.03), bezier = "quick" })
hl.animation({ leaf = "layers", enabled = animate, speed = speed(3.81), bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = animate, speed = speed(4), bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = animate, speed = speed(1.5), bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = animate, speed = speed(1.79), bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = animate, speed = speed(1.39), bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = animate, speed = speed(1.94), bezier = "almostLinear", style = style.workspace_style })
hl.animation({ leaf = "workspacesIn", enabled = animate, speed = speed(1.21), bezier = "almostLinear", style = style.workspace_style })
hl.animation({ leaf = "workspacesOut", enabled = animate, speed = speed(1.94), bezier = "almostLinear", style = style.workspace_style })

-- Scratchpad: its own style and durations, independent from workspace switching
local scratchpad = style.scratchpad
hl.animation({ leaf = "specialWorkspaceIn", enabled = animate, speed = scratchpad.time_in, bezier = "easeOutQuint", style = scratchpad.style })
hl.animation({ leaf = "specialWorkspaceOut", enabled = animate, speed = scratchpad.time_out, bezier = "easeOutQuint", style = scratchpad.style })
hl.animation({ leaf = "zoomFactor", enabled = animate, speed = speed(3), bezier = "easeOutQuint" })
