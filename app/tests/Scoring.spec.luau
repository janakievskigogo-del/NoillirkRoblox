--!strict
-- lune run tests/Scoring.spec
local Scoring = require("../src/shared/Scoring")

local expectedTiers = { "Breeze", "Cloud", "Stratosphere", "Aurora", "Lunar", "Supernova" }
local expectedPoints = { 10, 15, 30, 60, 85, 100 }
assert(#Scoring.Tiers == #expectedTiers)
for i, tier in Scoring.Tiers do
	assert(tier.name == expectedTiers[i])
	assert(tier.points == expectedPoints[i])
	assert(tier.meters == expectedPoints[i] * 10)
	assert(Scoring.awardedLift(tier, 0, 20000) == tier.meters)
	assert(Scoring.awardedLift(tier, 16000, 20000) == tier.meters)
	assert(Scoring.awardedLift(tier, 19995, 20000) == 5)
	assert(Scoring.awardedLift(tier, 20000, 20000) == 0)
end

local crowd = {
	"Supernova",
	"Lunar",
	"Aurora",
	"Stratosphere",
	"Stratosphere",
	"Cloud",
	"Cloud",
	"Cloud",
	"Breeze",
	"Breeze",
}
for rank, name in crowd do
	assert(Scoring.tier("Crowd", 1, rank, #crowd).name == name)
end

local function rare(share: number, name: string)
	assert(Scoring.tier("Rare", share, 2, 10).name == name)
end
rare(30, "Breeze")
rare(25, "Breeze")
rare(24.99, "Cloud")
rare(12, "Cloud")
rare(11.99, "Stratosphere")
rare(6, "Stratosphere")
rare(5.99, "Aurora")
rare(3, "Aurora")
rare(2.99, "Lunar")
rare(1.5, "Lunar")
rare(1.49, "Supernova")
assert(Scoring.tier("Rare", 3, 10, 10).name == "Supernova")
assert(Scoring.tier("Rare", 100, 1, 1).name == "Supernova")

assert(Scoring.titleFromCounts("Crowd", { Supernova = 3 }) == "Hive Mind")
assert(Scoring.titleFromCounts("Rare", { Supernova = 2, Lunar = 1 }) == "Trailblazer")
assert(Scoring.titleFromCounts("Crowd", { Aurora = 2 }) == "Good Instincts")
assert(Scoring.titleFromCounts("Rare", { Breeze = 1, Cloud = 1 }) == "Middle Ground")
assert(Scoring.titleFromCounts("Rare", {}) == "Follower")
print("Scoring: all checks pass")
