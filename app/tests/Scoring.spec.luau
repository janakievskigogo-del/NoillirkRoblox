--!strict
-- lune run tests/Scoring.spec
local S = require("../src/shared/Scoring")
local function b(mode, rank, n)
	return S.band(mode, rank, n).name
end
assert(b("Crowd", 1, 12) == "Top Pick")
assert(b("Crowd", 3, 12) == "Close Second")
assert(b("Crowd", 5, 12) == "Popular")
assert(b("Crowd", 10, 12) == "Known")
assert(b("Crowd", 11, 12) == "Deep Cut")
assert(b("Crowd", nil, 12) == "Missed")
assert(b("Rare", 1, 12) == "Too Common")
assert(b("Rare", 12, 12) == "Unicorn")
assert(b("Rare", 6, 12) == "Familiar")
assert(b("Rare", 8, 12) == "Offbeat")
assert(b("Rare", 11, 12) == "Rare Find")
assert(b("Rare", 9, 10) == "Rare Find")
assert(
	S.multiplier(1) == 1
		and S.multiplier(3) == 2
		and S.multiplier(8) == 3
		and S.multiplier(10) == 4
		and S.multiplier(40) == 4
)
assert(
	S.popsBalloon(S.Missed)
		and not S.popsBalloon(S.band("Crowd", 12, 12))
		and not S.popsBalloon(S.band("Rare", 1, 12))
)
assert(S.lift("Crowd", 1, 12) == 500 and S.lift("Crowd", 12, 12) == 150 and S.lift("Crowd", nil, 12) == 0)
assert(S.lift("Rare", 12, 12) == 600 and S.lift("Rare", 1, 12) == 200 and S.lift("Rare", 1, 1) == 200)
assert(S.title("Crowd", { "Top Pick", "Top Pick", "Top Pick" }) == "Hive Mind")
assert(S.title("Rare", { "Missed", "Missed" }) == "Follower")
for _, sample in
	{
		{ 0, 1 },
		{ 7999, 1 },
		{ 8000, 1 },
		{ 10000, 0.75 },
		{ 12000, 0.5 },
		{ 16000, 0.4 },
		{ 20000, 0.3 },
		{
			21000,
			0.3,
		},
	}
do
	assert(math.abs(S.liftMultiplier(sample[1]) - sample[2]) < 1e-9)
end
assert(S.awardedLift("Crowd", 1, 12, 7999, 20000) == 500)
assert(S.awardedLift("Crowd", 12, 12, 10000, 20000) == 113)
assert(S.awardedLift("Rare", 12, 12, 16000, 20000) == 240)
assert(S.awardedLift("Rare", nil, 12, 16000, 20000) == 0)
assert(S.awardedLift("Rare", 12, 12, 19995, 20000) == 5)
assert(S.awardedLift("Crowd", 1, 12, 20000, 20000) == 0)
print("Scoring: all checks pass")
