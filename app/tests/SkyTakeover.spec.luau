--!strict
local Owner = require("../src/shared/SkyTakeoverOwner")

local function climber(id: number, rarity: string, points: number, submittedAt: number?): Owner.Climber
	return { userId = id, rarity = rarity, points = points, submittedAt = submittedAt }
end

local grounded = climber(3, "GROUNDED", 150, 12)
local prime = climber(1, "TRUE NOILLIRK", 75, 4)
assert(Owner.select({ prime, grounded }) == 3, "The most points win even when that mascot has no sky scene")
assert(Owner.select({ grounded, prime }) == 3, "Selection is independent of reveal row order")

local ascending = {
	"GROUNDED",
	"TREETOP",
	"KITE",
	"CLOUD NINE",
	"JET STREAM",
	"SKY HIGH",
	"OVER THE MOON",
	"TRUE NOILLIRK",
}
for i = 2, #ascending do
	local lower = climber(1, ascending[i - 1], 100, 6)
	local higher = climber(2, ascending[i], 100, 20)
	assert(Owner.select({ lower, higher }) == 2, "Rarer mascots win equal points across the full tier ladder")
end

local late = climber(1, "SKY HIGH", 200, 24)
local early = climber(2, "SKY HIGH", 200, 9)
local noTime = climber(0, "SKY HIGH", 200, nil)
assert(
	Owner.select({ late, noTime, early }) == 2,
	"Earliest accepted submission wins equal points and rarity"
)
assert(Owner.select({ noTime, late }) == 1, "A missing submission time sorts after accepted submissions")
assert(Owner.select({ early, climber(1, "SKY HIGH", 200, 9) }) == 1, "Lowest UserId breaks equal timestamps")
assert(
	Owner.select({ climber(1, "TRUE NOILLIRK", 0, nil), climber(2, "KITE", -1, 8) }) == nil,
	"Only positive points qualify"
)
assert(Owner.select({}) == nil, "An empty room has no winner")

print("Sky takeover owner selection passed")
