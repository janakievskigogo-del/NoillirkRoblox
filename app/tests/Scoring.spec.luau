--!strict
-- lune run tests/Scoring.spec
local Scoring = require("../src/shared/Scoring")

local expected = {
	{ "Grounded", "Common", 4 },
	{ "Treetop", "Uncommon", 8 },
	{ "Kite", "Rare", 16 },
	{ "Cloud Nine", "Epic", 32 },
	{ "Jet Stream", "Legendary", 64 },
	{ "Sky High", "Mythic", 100 },
}
assert(#Scoring.Tiers == #expected)
for i, t in Scoring.Tiers do
	local e = expected[i]
	assert(t.name == e[1] and t.rarity == e[2] and t.points == e[3], t.name)
	assert(t.meters == t.points * 20, t.name)
	assert(Scoring.awardedLift(t, 0, 20000) == t.meters)
	assert(Scoring.awardedLift(t, 19990, 20000) == 10)
	assert(Scoring.awardedLift(t, 20000, 20000) == 0)
end

local function name(mode, rank, count)
	return Scoring.tier(mode, 1, rank, count).name
end
-- Crowd, 20-answer board: 1 Sky High, 2-4 Jet Stream, 5-9 Cloud Nine, then thirds of the remaining 11.
assert(name("Crowd", 1, 20) == "Sky High")
for rank = 2, 4 do
	assert(name("Crowd", rank, 20) == "Jet Stream", rank)
end
for rank = 5, 9 do
	assert(name("Crowd", rank, 20) == "Cloud Nine", rank)
end
for rank = 10, 13 do
	assert(name("Crowd", rank, 20) == "Kite", rank)
end
for rank = 14, 17 do
	assert(name("Crowd", rank, 20) == "Treetop", rank)
end
for rank = 18, 20 do
	assert(name("Crowd", rank, 20) == "Grounded", rank)
end
-- Share never matters.
assert(Scoring.tier("Crowd", 1, 1, 20).name == "Sky High")
assert(Scoring.tier("Crowd", 99, 20, 20).name == "Grounded")
-- Rare mirrors the board.
assert(name("Rare", 20, 20) == "Sky High")
assert(name("Rare", 1, 20) == "Grounded")
assert(name("Rare", 17, 20) == "Jet Stream")
-- Every board length 18-30 spans all six tiers.
for count = 18, 30 do
	local seen = {}
	for rank = 1, count do
		seen[name("Crowd", rank, count)] = true
	end
	for _, e in expected do
		assert(seen[e[1]], `{count}-answer board misses {e[1]}`)
	end
end
-- A perfect 7-prompt run is 700 points = 14,000 m.
local top = Scoring.tier("Crowd", 0, 1, 20)
assert(top.points * 7 == 700 and top.meters * 7 == 14000)
-- 20,000 m (landmark) is 1,000 cumulative points; 100,000 m is 5,000.
assert(1000 * Scoring.MetersPerPoint == 20000 and 5000 * Scoring.MetersPerPoint == 100000)

assert(Scoring.titleFromCounts("Crowd", { ["Sky High"] = 3 }) == "Hive Mind")
assert(Scoring.titleFromCounts("Rare", { ["Sky High"] = 2, ["Jet Stream"] = 1 }) == "Trailblazer")
assert(Scoring.titleFromCounts("Crowd", { ["Cloud Nine"] = 2 }) == "Good Instincts")
assert(Scoring.titleFromCounts("Rare", { Grounded = 1, Kite = 1 }) == "Middle Ground")
assert(Scoring.titleFromCounts("Rare", {}) == "Follower")
print("Scoring: all checks pass")
