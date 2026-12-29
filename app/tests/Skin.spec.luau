--!strict
-- Every location draws every frame shape: whole-pixel art, inside its reach, within a frame budget, and one look per
-- place. Also pins the heights where the look changes to the places the world draws.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function noop() end
local env = setmetatable({
	Color3 = roblox.Color3,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	Vector2 = roblox.Vector2,
	Instance = roblox.Instance,
	Enum = roblox.Enum,
	workspace = {},
	game = {
		GetService = function(_, name: string)
			return if name == "Workspace"
				then { CurrentCamera = { ViewportSize = roblox.Vector2.new(1454, 764) } }
				else { RenderStepped = { Connect = noop }, Heartbeat = { Connect = noop } }
		end,
	},
}, { __index = getfenv(0) } :: any)
local Skin =
	luau.load(fs.readFile("src/client/Skin.luau"), { debugName = "Skin", environment = env :: any })()

local PLACES = { "forest", "village", "mountains", "aurora", "space" }
-- Cells wide and tall, reach allowed past the box, and the most Frames one may use.
local SHAPES = {
	{ "plate", 60, 20, 900 },
	{ "button", 80, 18, 40 },
	{ "rim", 80, 18, 500 },
	{ "well", 90, 22, 60 },
	{ "board", 200, 90, 1500 },
	{ "hanger", 5, 40, 300 },
	{ "pole", 5, 150, 900 },
	{ "dial", 21, 21, 260 },
	{ "stall", 150, 9, 300 },
}
local looks: { [string]: string } = {}
for _, place in PLACES do
	for _, shape in SHAPES do
		local kind, w, h, budget =
			shape[1] :: string, shape[2] :: number, shape[3] :: number, shape[4] :: number
		local rects = Skin.art(kind, place, w, h, {})
		local label = `{place} {kind}`
		assert(#rects > 0, label .. " draws nothing")
		assert(#rects <= budget, `{label} uses {#rects} frames`)
		local prints = {}
		for _, r in rects do
			assert(r.w >= 1 and r.h >= 1, label .. " has an empty strip")
			for _, n in { r.x, r.y, r.w, r.h } do
				assert(n % 1 == 0, label .. " leaves the pixel grid")
			end
			table.insert(prints, `{r.x},{r.y},{r.w},{r.h},{r.color}`)
		end
		local look = table.concat(prints, ";")
		-- Buttons are plain and the stall's awning is the same cloth everywhere; forest and village share their rope.
		if kind ~= "button" and kind ~= "stall" and not (kind == "hanger" and place == "village") then
			assert(looks[kind .. look] == nil, `{label} looks like {looks[kind .. look]}`)
			looks[kind .. look] = place
		end
		assert(Skin.art(kind, place, w, h, {}) == rects, label .. " is repainted instead of reused")
	end
end
assert(Skin.cell() == 3, "Monitors use 3 px cells")

-- The look changes where the scenery does.
for _, step in
	{
		{ 0, "forest" },
		{ 449, "forest" },
		{ 450, "village" },
		{ 999, "village" },
		{ 1000, "mountains" },
		{ 7999, "mountains" },
		{ 8000, "aurora" },
		{ 19999, "aurora" },
		{ 20000, "space" },
	}
do
	local height, place = step[1] :: number, step[2] :: string
	assert(
		Skin.forAltitude(height) == place,
		`{height} m should look like {place}, not {Skin.forAltitude(height)}`
	)
end
print("Location frames: five places, nine shapes, pixel grid, budgets, reuse and heights passed")
