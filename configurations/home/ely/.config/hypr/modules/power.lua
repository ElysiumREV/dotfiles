--------------------
-- POWER STATE
--------------------
-- Decides how much eye candy the session gets from the power profile. Only
-- applies to machines with a battery, so the desktop always keeps the full
-- visuals.
--
--   performance: everything
--   balanced:    M.eco (no blur, shadows, dim or transparency), animations stay
--   power-saver: M.eco and M.saver (no animations either)
--
-- scripts/power-watch.sh reloads the config when the profile changes.

local M = {}

local function read(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local value = f:read("l")
	f:close()
	return value
end

local function first_supply(prefix)
	-- BAT0/BAT1, ADP0/ADP1/AC... are the usual names
	for _, name in ipairs({ prefix .. "0", prefix .. "1", prefix }) do
		local value = read("/sys/class/power_supply/" .. name .. "/type")
		if value then
			return "/sys/class/power_supply/" .. name
		end
	end
	return nil
end

M.has_battery = first_supply("BAT") ~= nil

-- power-profiles-daemon writes the profile to EPP: "performance", "balance_*"
-- (balance_power or balance_performance) for balanced, "power" for power-saver.
-- Keep in sync with state() in scripts/power-watch.sh.
local epp = read("/sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference") or ""

M.eco = M.has_battery and epp ~= "" and epp ~= "performance"
M.saver = M.eco and epp == "power"

return M
