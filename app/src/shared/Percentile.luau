--!strict
local Percentile = {}

-- Standard normal CDF using Abramowitz and Stegun 26.2.17.
function Percentile.calculate(altitude: number, mean: number, sd: number): (number, number)
	assert(sd > 0, "Percentile standard deviation must be positive")
	local z = math.clamp((altitude - mean) / sd, -3, 3)
	local t = 1 / (1 + 0.2316419 * math.abs(z))
	local polynomial = (
		(((1.330274429 * t - 1.821255978) * t + 1.781477937) * t - 0.356563782) * t + 0.319381530
	) * t
	local tail = polynomial * math.exp(-0.5 * z * z) / math.sqrt(2 * math.pi)
	local probability = if z < 0 then tail else 1 - tail
	return math.clamp(math.round(probability * 100), 0, 99), z
end

return Percentile
