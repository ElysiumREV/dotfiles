--------------------
-- CUSTOM LAYOUTS
--------------------
-- "socials" (workspace 4): chat apps side by side in a main area on the left,
-- everything else (Telegram, ZapFast...) stacked in a narrow column on the right.
-- Placement depends on the app, not on the order windows were opened in,
-- which is what dwindle/master would do.

local M = {}

-- Width of the main area when the side column is in use
M.main_ratio = 0.68

-- Lowercased class/initial class patterns (Lua patterns) of the main apps
local MAIN = {
	"^discord",
	"^vesktop$",
	-- Discord Phoenix, also when started through the Sunbird launcher
	"^com%.discord%.",
	"^salinha$",
}

local function is_main(window)
	if not window then
		return false
	end
	for _, name in ipairs({ window.class or "", window.initial_class or "" }) do
		name = name:lower()
		for _, pattern in ipairs(MAIN) do
			if name:find(pattern) then
				return true
			end
		end
	end
	return false
end

-- Splits `box` into `n` columns of equal width
local function columns(box, n)
	local out = {}
	local w = box.w / n
	for i = 0, n - 1 do
		out[#out + 1] = { x = box.x + i * w, y = box.y, w = w, h = box.h }
	end
	return out
end

-- Splits `box` into `n` rows of equal height
local function rows(box, n)
	local out = {}
	local h = box.h / n
	for i = 0, n - 1 do
		out[#out + 1] = { x = box.x, y = box.y + i * h, w = box.w, h = h }
	end
	return out
end

hl.layout.register("socials", {
	recalculate = function(ctx)
		local main, side = {}, {}
		for _, target in ipairs(ctx.targets) do
			table.insert(is_main(target.window) and main or side, target)
		end

		local area = ctx.area
		local main_box, side_box = area, area
		if #main > 0 and #side > 0 then
			local main_w = math.floor(area.w * M.main_ratio)
			main_box = { x = area.x, y = area.y, w = main_w, h = area.h }
			side_box = { x = area.x + main_w, y = area.y, w = area.w - main_w, h = area.h }
		end

		-- Main apps side by side; the side column stacks vertically
		for i, box in ipairs(columns(main_box, math.max(#main, 1))) do
			if main[i] then
				main[i]:place(box)
			end
		end
		for i, box in ipairs(rows(side_box, math.max(#side, 1))) do
			if side[i] then
				side[i]:place(box)
			end
		end
	end,
})

return M
