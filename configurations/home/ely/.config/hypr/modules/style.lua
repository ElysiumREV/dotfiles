--------------------
-- ACTIVE STYLE
--------------------
-- Resolves the visual style (geometry and effects; the palette always comes
-- from Matugen via modules/colors.lua). The active id is chosen in Quickshell
-- (settings.json -> theme.style) and written as a single word to
-- ~/.local/state/quickshell/style. Missing file or unknown id -> "material".
--
-- Adding a style: create styles/<id>.lua returning only the tokens that
-- differ from styles/material.lua (nested tables are merged key by key).

local DEFAULT = "material"

local function read_id()
	local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
	local f = io.open(state .. "/quickshell/style", "r")
	if not f then
		return DEFAULT
	end
	local id = f:read("l")
	f:close()
	-- Only plain ids, so the value can never point require() elsewhere
	if not id or not id:match("^[%w_-]+$") then
		return DEFAULT
	end
	return id
end

local function merge(base, over)
	local out = {}
	for k, v in pairs(base) do
		out[k] = v
	end
	for k, v in pairs(over) do
		if type(v) == "table" and type(out[k]) == "table" then
			out[k] = merge(out[k], v)
		else
			out[k] = v
		end
	end
	return out
end

local base = require("styles." .. DEFAULT)
local id = read_id()
local style = base

if id ~= DEFAULT then
	local ok, preset = pcall(require, "styles." .. id)
	if ok and type(preset) == "table" then
		style = merge(base, preset)
	else
		print("[style] Unknown or broken style '" .. id .. "', using " .. DEFAULT)
		id = DEFAULT
	end
else
	-- Shallow/deep clone base so user overrides never mutate the cached module table.
	style = merge(base, {})
end

-- Apply unified user overrides written by Quickshell (StyleControl.qml).
local function apply_overrides(target)
	local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
	local f = io.open(state .. "/quickshell/overrides", "r")
	if not f then
		return
	end

	for line in f:lines() do
		local key, val = line:match("^([%w_]+)=([%w_-]+)$")
		if key and val then
			local num = tonumber(val)
			if key == "border_size" and num and num >= 0 then
				target.border_size = math.min(8, math.floor(num))
			elseif key == "rounding" and num and num >= 0 then
				target.rounding = math.min(32, math.floor(num))
			elseif key == "gaps" and num and num >= 0 then
				local g = math.min(32, math.floor(num))
				target.gaps_in = g
				target.gaps_out = g * 2
			elseif key == "shadow" then
				if val == "on" then
					target.shadow.enabled = true
				elseif val == "off" then
					target.shadow.enabled = false
				end
			elseif key == "shadow_range" and num and num >= 0 then
				target.shadow.range = math.max(1, math.min(64, math.floor(num)))
			elseif key == "blur" then
				if val == "on" then
					target.blur.enabled = true
				elseif val == "off" then
					target.blur.enabled = false
				end
			elseif key == "blur_size" and num and num >= 1 then
				local s = math.max(1, math.min(20, math.floor(num)))
				target.blur.size = s
				target.blur.passes = s <= 3 and 2 or 3
			elseif key == "surface_opacity" and num and num >= 70 and num <= 100 then
				target.inactive_opacity = num / 100.0
			end
		end
	end
	f:close()
end

apply_overrides(style)
style.id = id
return style
