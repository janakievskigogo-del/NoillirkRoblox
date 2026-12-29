--!strict
-- The opening drop: the bar never stalls or jumps, while the pet holds still, winds up, then falls without ever
-- turning back and lands with the bar.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function node(): any
	return setmetatable({}, {
		__index = function()
			return node()
		end,
	})
end
local environment: any = {
	game = { GetService = node },
	script = node(),
	require = function()
		return {}
	end,
}
local Arrival: any = luau.load(fs.readFile("src/client/Arrival.luau"), {
	debugName = "Arrival",
	environment = setmetatable(environment, { __index = getfenv() }) :: any,
})()

local function near(actual: number, expected: number, slack: number, what: string)
	assert(math.abs(actual - expected) <= slack, `{what}: {actual}, expected {expected}`)
end

near(Arrival.progress(0), 0, 0, "bar at the start")
near(Arrival.progress(1), 0.7, 1e-9, "bar after one second")
near(Arrival.progress(2.1), 0.9, 1e-9, "bar at the treetops")
near(Arrival.progress(3.1), 1, 0, "bar at the lobby")
near(Arrival.progress(9), 1, 0, "bar after the drop")
near(Arrival.height(0), 1, 1e-9, "height at the Moon Gate")
near(Arrival.height(1), 0, 1e-9, "height at the pond")

local bar = Arrival.progress(0.001)
for i = 2, 3100 do
	local progress = Arrival.progress(i / 1000)
	assert(progress > bar, `bar stalls at {i} ms`)
	assert(progress - bar < 0.002, `bar jumps at {i} ms`)
	bar = progress
end

local start = Arrival.fall(0)
near(Arrival.fall(0.75), start, 0, "the pet stays at the top until its wind-up ends")
near(Arrival.fall(3.1), 0, 1e-9, "and lands with the bar")
local height = start
for i = 751, 3100 do
	local now = Arrival.fall(i / 1000)
	assert(now < height, `drop stalls or climbs at {i} ms`)
	assert(height - now < 0.004, `drop jumps at {i} ms: {height - now}`)
	height = now
end
-- The village (below 1,700 px of the track) keeps most of the drop.
assert(Arrival.fall(1.3) * 7225.6 > 700 and Arrival.fall(2) * 7225.6 > 280, "the village is not rushed")

local function pose(t: number): { number }
	local at = Arrival.pose(t)
	return { at.up, at.lean, at.tuck, at.trail, at.still }
end
for _, t in { 0, 0.2, 0.35 } do
	local at = pose(t)
	assert(at[1] == 0 and at[2] == 0 and at[3] == 0 and at[4] == 0 and at[5] == 1, `the pet moves at {t} s`)
end
local wound, dived, settled = Arrival.pose(0.74), Arrival.pose(0.87), Arrival.pose(1.8)
assert(wound.up > 11 and wound.lean < -12 and wound.tuck > 2.9, "wound up: legs in, up, leaning back")
assert(dived.up < -14 and dived.lean > 16 and dived.trail > 3, "dives nose first ahead of its balloons")
assert(settled.up == 0 and settled.lean == 0 and settled.still == 0, "then floats as usual")
local before = pose(0)
for i = 1, 3100 do
	local at = pose(i / 1000)
	for part, limit in { 0.6, 0.6, 0.2, 0.2, 0.01 } do
		assert(math.abs(at[part] - before[part]) < limit, `pose {part} snaps at {i} ms`)
	end
	before = at
end
print("Arrival progress and drop curves passed")
