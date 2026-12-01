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
end

style.id = id
return style
