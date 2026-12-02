--------------------
-- STYLE: TERMINAL
--------------------
-- TUI-like look: square corners, thick borders, flat and opaque surfaces
-- (no blur, transparency, shadow or dim) and short slide animations without
-- zoom. Only what differs from styles/material.lua.

return {
	-- Tight but not zero: 4px between windows and at the edges
	gaps_in = 2,
	gaps_out = 4,

	border_size = 2,
	-- Without shadow or dim, unfocused windows need a slightly more visible edge
	inactive_border = "outline_variant",
	rounding = 0,
	inactive_opacity = 1.0,

	blur = { enabled = false },
	shadow = { enabled = false },
	dim = { enabled = false },

	-- ~0.3x the Material durations: windows open in ~120ms
	animation_scale = 0.3,
	window_style = "slide",
	-- Workspaces slide too, in bar order, so switching reads as moving sideways
	workspace_style = "slide",
	-- Drop-down terminal feel: full vertical slide, no fade
	scratchpad = {
		style = "slidevert",
		time_in = 1.8,
		time_out = 1.2,
	},
}
