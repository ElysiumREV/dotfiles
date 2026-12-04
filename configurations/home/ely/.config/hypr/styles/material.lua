--------------------
-- STYLE: MATERIAL
--------------------
-- Base preset: every style token with its Material value. Other presets in
-- this directory only return the tokens that differ; modules/style.lua merges
-- them over this one. Mirrors quickshell/styles/Style.qml.
--
-- Colors are Matugen role names (keys of modules/colors.lua), not values, so
-- a style decides how the palette is used, never the palette itself.
-- Eco mode (modules/power.lua) still turns effects off on top of any style.

return {
	-- gaps_in applies to each window, so gaps_out = 2 * gaps_in keeps the space
	-- between windows equal to the space at the screen edges
	gaps_in = 8,
	gaps_out = 16,
	gaps_workspaces = 50,

	border_size = 1,
	active_border = "primary",
	inactive_border = "surface_variant",

	rounding = 10,
	rounding_power = 2,
	-- Material 3 surfaces are opaque: hierarchy comes from tone and elevation
	-- (shadow), not from translucency
	inactive_opacity = 1.0,

	blur = {
		enabled = false,
		size = 5,
		passes = 3,
	},
	shadow = {
		enabled = true,
		range = 25,
		render_power = 3,
		color = "rgba(00000020)",
	},
	dim = {
		enabled = true,
		strength = 0.05,
		special = 0.2,
	},

	animations = true,
	-- Multiplies every animation duration (Hyprland speed is in deciseconds)
	animation_scale = 1.0,
	-- Style of windows opening/closing: "popin <percent>", "slide", "gnomed"...
	window_style = "popin 87%",
	-- Workspace switch effect: "fade", "slide", "slidevert", "slidefade 20%"...
	workspace_style = "fade",
	-- Scratchpad (special workspace) opening/closing. Durations in deciseconds,
	-- not multiplied by animation_scale: it covers the whole screen, so scaled
	-- down it would just pop in.
	scratchpad = {
		style = "slidefadevert 20%",
		time_in = 3.5,
		time_out = 2,
	},
}
