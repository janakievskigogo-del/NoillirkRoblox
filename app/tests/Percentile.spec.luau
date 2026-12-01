--!strict
local Percentile = require("../src/shared/Percentile")

local function check(altitude: number, expectedPercentile: number, expectedZ: number)
	local percentile, z = Percentile.calculate(altitude, 5000, 1000)
	assert(
		percentile == expectedPercentile and z == expectedZ,
		`{altitude} m gave percentile {percentile}, z={z}`
	)
end

check(0, 0, -3)
check(3000, 2, -2)
check(4000, 16, -1)
check(4500, 31, -0.5)
check(5000, 50, 0)
check(5500, 69, 0.5)
check(6000, 84, 1)
check(7000, 98, 2)
check(25000, 99, 3)

print("Percentile: all checks pass")
