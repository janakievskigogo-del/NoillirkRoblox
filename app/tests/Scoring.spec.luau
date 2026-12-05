--!strict
-- lune run tests/Scoring.spec
local Scoring = require("../src/shared/Scoring")
local AltitudeCurve = require("../src/shared/AltitudeCurve")
local Percentile = require("../src/shared/Percentile")

local expected = {
	{ "Grounded", "#6488EA", 4 },
	{ "Treetop", "#38BDF8", 8 },
	{ "Kite", "#22C55E", 16 },
	{ "Cloud Nine", "#F59E0B", 32 },
	{ "Jet Stream", "#EF4444", 64 },
	{ "Sky High", "#FACC15", 100 },
	{ "True Noillirk", "#FACC15", 200 },
}
assert(#Scoring.Tiers == #expected)
for i, t in Scoring.Tiers do
	local e = expected[i]
	assert(t.name == e[1] and Scoring.colorHex(t.name) == e[2] and t.points == e[3], t.name)
	assert(AltitudeCurve.gain(0, t.points) >= 1, t.name)
end
assert(Scoring.colorHex("Over the Moon") == "#EC4899", "Over the Moon color")
assert(Scoring.colorHex(nil) == "#57323C", "Miss color fallback")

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
-- Share only matters at #1: >= 60% consensus upgrades Sky High to True Noillirk (Crowd only).
assert(Scoring.tier("Crowd", 1, 1, 20).name == "Sky High")
assert(Scoring.tier("Crowd", 59, 1, 20).name == "Sky High")
local topConsensus = Scoring.tier("Crowd", 60, 1, 20)
assert(topConsensus.name == "True Noillirk" and topConsensus.points == 200 and topConsensus.surge == 1.5)
assert(Scoring.tier("Crowd", 99, 2, 20).name == "Jet Stream")
assert(Scoring.tier("Crowd", 99, 20, 20).name == "Grounded")
assert(Scoring.tier("Rare", 70, 20, 20).name == "Sky High")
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
	for i = 1, 6 do
		assert(seen[expected[i][1]], `{count}-answer board misses {expected[i][1]}`)
	end
end
-- Seven base Sky High scores set the 700-point percentile benchmark and the 14,000 m curve anchor.
local top = Scoring.tier("Crowd", 0, 1, 20)
assert(top.points * 7 == 700 and AltitudeCurve.altitude(700) == 14000)
local benchmark = top.points * 7
local aboveBenchmark = top.points * 6 + topConsensus.points
local maxPercentile, maxZ = Percentile.calculate(benchmark, 7)
local bonusPercentile, bonusZ = Percentile.calculate(aboveBenchmark, 7)
assert(aboveBenchmark == 800 and bonusPercentile == maxPercentile and bonusZ == maxZ)
-- Calibration anchors and pacing.
local function near(a, b, tolerance)
	return math.abs(a - b) <= tolerance
end
assert(near(AltitudeCurve.altitude(64), 18, 0.01) and near(AltitudeCurve.altitude(150), 250, 0.01))
assert(near(AltitudeCurve.altitude(250), 1100, 0.01) and near(AltitudeCurve.altitude(400), 5200, 0.01))
assert(near(AltitudeCurve.altitude(500), 8600, 0.01))
local previous = -1
for p = 0, 3000, 0.25 do
	local a = AltitudeCurve.altitude(p)
	assert(a >= previous, `curve dips at {p}`)
	previous = a
	assert(near(AltitudeCurve.points(a), p, 0.01), `inverse drifts at {p}`)
end
-- Endless keeps climbing 38-45 m per point past 700 points.
local slope = AltitudeCurve.altitude(1000) - AltitudeCurve.altitude(999)
assert(slope >= 38 and slope <= 45)
assert(AltitudeCurve.gain(AltitudeCurve.altitude(400), 100) >= 3000) -- high-altitude Sky High
assert(AltitudeCurve.gain(0, 4) == 1) -- every matched answer lifts at least 1 m
-- Consensus weight stays within 0.85x-1.25x and favours the better spot inside a tier.
for count = 12, 30 do
	for rank = 1, count do
		for _, share in { 0, 1, 5, 20, 70 } do
			for _, mode in { "Crowd", "Rare" } do
				local w = Scoring.weight(mode :: any, share, rank, count)
				assert(w >= 0.85 and w <= 1.25, `{mode} {rank}/{count} {share}: {w}`)
			end
		end
	end
end
assert(Scoring.weight("Crowd", 10, 2, 20) > Scoring.weight("Crowd", 10, 4, 20))
assert(Scoring.weight("Crowd", 60, 1, 20) > Scoring.weight("Crowd", 15, 1, 20))

assert(Scoring.titleFromCounts("Crowd", { ["Sky High"] = 3 }) == "Hive Mind")
assert(Scoring.titleFromCounts("Rare", { ["Sky High"] = 2, ["Jet Stream"] = 1 }) == "Trailblazer")
assert(Scoring.titleFromCounts("Crowd", { ["Cloud Nine"] = 2 }) == "Good Instincts")
assert(Scoring.titleFromCounts("Rare", { Grounded = 1, Kite = 1 }) == "Middle Ground")
assert(Scoring.titleFromCounts("Rare", {}) == "Follower")
print("Scoring: all checks pass")
