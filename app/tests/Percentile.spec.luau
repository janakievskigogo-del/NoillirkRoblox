--!strict
local Percentile = require("../src/shared/Percentile")

local function check(score: number, prompts: number, expectedPercentile: number, expectedZ: number?)
	local percentile, z = Percentile.calculate(score, prompts)
	assert(percentile == expectedPercentile, `{score}/{prompts * 100} gave percentile {percentile}`)
	if expectedZ then
		assert(math.abs(z - expectedZ) < 0.00001, `Percentile {percentile} gave z={z}, expected {expectedZ}`)
	end
end

check(940, 15, 69, 0.495850)
check(500, 15, 37, -0.331853)
check(1200, 15, 87, 1.126391)
check(1450, 15, 98, 2.053749)
check(0, 15, 10, -1.281552)
check(0, 0, 10, -1.281552) -- Ranked forfeit before a prompt settles.
check(350, 7, 55)
check(500, 10, 55) -- Same efficiency with a different number of prompts.
check(1600, 15, 99, 2.326348)

for _, anchor in { { 35, 38 }, { 55, 60 }, { 65, 72 }, { 75, 82 }, { 85, 92 }, { 93, 96 }, { 100, 99 } } do
	check(anchor[1], 1, anchor[2])
end

local previousPercentile, previousZ = Percentile.calculate(0, 15)
for score = 1, 1500 do
	local percentile, z = Percentile.calculate(score, 15)
	assert(percentile >= previousPercentile and z >= previousZ, `Ranking decreased at score {score}`)
	assert(percentile == previousPercentile or z > previousZ, `z did not increase at percentile {percentile}`)
	previousPercentile, previousZ = percentile, z
end

print("Percentile: all checks pass")
