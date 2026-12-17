--------------------
-- PER-MONITOR WORKSPACES (10 per independent monitor)
--------------------
-- Gives each active, non-mirrored monitor its own block of 10 workspaces:
--   Monitor 1 (primary: DP-1 / eDP-1): 1..10
--   Monitor 2:                        11..20
--   Monitor 3:                        21..30
-- With a single monitor connected, behavior is identical to 1..10.

local M = {}

M.PER_MONITOR = 10

local PRIMARY_NAMES = {
	["DP-1"] = true,
	["eDP-1"] = true,
}

local function is_mirrored(mon)
	local m = mon.mirror_of or mon.mirrorOf
	if type(m) == "string" and m ~= "" and m ~= "none" then
		return true
	end
	if type(m) == "table" and m.name and m.name ~= "" then
		return true
	end
	return false
end

-- Deterministic ordering shared with Quickshell's Workspaces.qml:
-- primary output (DP-1 / eDP-1) always first, then ascending monitor id / name.
function M.sorted_monitors()
	local list = {}
	for _, mon in ipairs(hl.get_monitors() or {}) do
		if mon and mon.name and mon.enabled ~= false and mon.disabled ~= true and not is_mirrored(mon) then
			list[#list + 1] = mon
		end
	end
	table.sort(list, function(a, b)
		local ap = PRIMARY_NAMES[a.name] and 0 or 1
		local bp = PRIMARY_NAMES[b.name] and 0 or 1
		if ap ~= bp then
			return ap < bp
		end
		local aid = tonumber(a.id) or 999
		local bid = tonumber(b.id) or 999
		if aid ~= bid then
			return aid < bid
		end
		return (a.name or "") < (b.name or "")
	end)
	return list
end

-- 0-based index of `mon` (defaults to the currently focused monitor).
function M.monitor_index(mon)
	local target = mon or hl.get_active_monitor()
	if not target or not target.name then
		return 0
	end
	for idx, item in ipairs(M.sorted_monitors()) do
		if item.name == target.name then
			return idx - 1
		end
	end
	return 0
end

-- Maps a local slot (1..10) on `mon` (or focused monitor) to a global workspace ID.
function M.workspace_for(slot, mon)
	local clamped = math.max(1, math.min(M.PER_MONITOR, tonumber(slot) or 1))
	return M.monitor_index(mon) * M.PER_MONITOR + clamped
end

-- Binds each monitor's 10-workspace block via workspace rules.
function M.sync_rules()
	local monitors = M.sorted_monitors()
	for idx, mon in ipairs(monitors) do
		local base = (idx - 1) * M.PER_MONITOR
		for slot = 1, M.PER_MONITOR do
			hl.workspace_rule({
				workspace = tostring(base + slot),
				monitor = mon.name,
				default = (slot == 1) and true or nil,
			})
		end
	end
end

function M.schedule_sync(delay_ms)
	hl.timer(M.sync_rules, { timeout = delay_ms or 250, type = "oneshot" })
end

-- Apply on startup/reload and whenever monitors are added or removed.
M.sync_rules()
hl.on("monitor.added", function()
	M.schedule_sync(300)
end)
hl.on("monitor.removed", function()
	M.schedule_sync(300)
end)

return M
