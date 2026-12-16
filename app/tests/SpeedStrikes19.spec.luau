--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local environment: { [string]: any } = table.clone(roblox)
environment.Random = {
	new = function()
		error("Use the seeded test randomizer")
	end,
}
local modules: { [string]: any } = {
	Bands = {
		altitudeToPixels = function(altitude: number): number
			return altitude
		end,
	},
}
environment.script = { Parent = { Art = "Art", Bands = "Bands" } }
environment.require = function(name: string)
	return assert(modules[name], name)
end
for _, name in { "Art", "SpeedStrikes" } do
	local source = fs.readFile("src/client/World/" .. name .. ".luau")
	modules[name] = luau.load(source, { debugName = name, environment = environment })()
end

local state = 19
local function randomUnit(): number
	state = state * 16807 % 2147483647
	return state / 2147483647
end
local random = {
	NextNumber = function(_self, low: number?, high: number?): number
		local min, max = low or 0, high or 1
		return min + randomUnit() * (max - min)
	end,
	NextInteger = function(_self, low: number, high: number): number
		return low + math.floor(randomUnit() * (high - low + 1))
	end,
}
local parent = roblox.Instance.new("Frame") :: any
parent.AbsoluteSize = roblox.Vector2.new(375, 667)
local strikes = modules.SpeedStrikes.create(parent, random)
local pool = parent:GetChildren()
assert(#pool == 26, "A single pool covers the highest tier")

local function visibleCount(): number
	local count = 0
	for _, strike in pool do
		if strike.Visible then
			count += 1
		end
	end
	return count
end

local expected = { { 0, 1 }, { 2, 3 }, { 5, 7 }, { 9, 12 }, { 14, 18 }, { 20, 26 } }
for tier, range in expected do
	local seen = {}
	for _ = 1, 100 do
		strikes.start(tier)
		strikes.update(1 / 60, 1)
		local count = visibleCount()
		assert(count >= range[1] and count <= range[2], "Tier " .. tier .. " count out of range")
		seen[count] = true
	end
	for count = range[1], range[2] do
		assert(seen[count], "Tier " .. tier .. " never picked " .. count)
	end
end

for tier = 1, 6 do
	for _ = 1, 30 do
		strikes.start(tier, true)
		strikes.update(1 / 60, 1)
		assert(visibleCount() <= 5, "Village (quiet) bursts stay small")
	end
end
strikes.start(6)
strikes.update(1 / 60, 1)
strikes.update(1 / 60, 0.2)
assert(visibleCount() >= 20 and pool[1].BackgroundTransparency > 0.8, "Visible strikes fade near arrival")
strikes.update(1 / 60, 0)
assert(visibleCount() == 0, "All strikes clear at the end of the climb")
strikes.start(nil)
strikes.update(1 / 60, 1)
assert(visibleCount() == 0, "An ascent without a settled answer has no strikes")
assert(#parent:GetChildren() == #pool, "Climbs reuse the original pool")

-- Every strike falls straight down: no rotation and no sideways drift while it falls.
strikes.start(6)
strikes.update(1 / 60, 1)
local columns = {}
for i, strike in pool do
	assert(strike.Rotation == 0, "Strikes are vertical")
	columns[i] = strike.Position.X.Scale
end
for _ = 1, 40 do
	strikes.update(1 / 60, 1)
end
for i, strike in pool do
	if strike.Visible then
		assert(strike.Position.X.Scale == columns[i], "Strikes never drift sideways")
	end
end

print(
	"Speed strikes passed all six count ranges, arrival fade, clearing, pool reuse, and straight-down falls"
)
