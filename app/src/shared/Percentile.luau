--!strict
local Percentile = {}

local ANCHORS = {
	{ 0, 10 },
	{ 0.35, 38 },
	{ 0.55, 60 },
	{ 0.65, 72 },
	{ 0.75, 82 },
	{ 0.85, 92 },
	{ 0.93, 96 },
	{ 1, 99 },
}

-- Standard normal CDF using Abramowitz and Stegun 26.2.17.
local function normalCdf(z: number): number
	local t = 1 / (1 + 0.2316419 * math.abs(z))
	local polynomial = (
		(((1.330274429 * t - 1.821255978) * t + 1.781477937) * t - 0.356563782) * t + 0.319381530
	) * t
	local tail = polynomial * math.exp(-0.5 * z * z) / math.sqrt(2 * math.pi)
	return if z < 0 then tail else 1 - tail
end

local function inverseNormalCdf(probability: number): number
	local low, high = -3, 3
	for _ = 1, 24 do
		local mid = (low + high) / 2
		if normalCdf(mid) < probability then
			low = mid
		else
			high = mid
		end
	end
	return (low + high) / 2
end

-- Calibrated score efficiency curve for every run mode.
function Percentile.calculate(score: number, prompts: number): (number, number)
	local efficiency = if prompts > 0 then math.clamp(score / (prompts * 100), 0, 1) else 0
	local percentile = 99
	for i = 2, #ANCHORS do
		local upper = ANCHORS[i]
		if efficiency <= upper[1] then
			local lower = ANCHORS[i - 1]
			local t = (efficiency - lower[1]) / (upper[1] - lower[1])
			percentile = math.clamp(math.round(lower[2] + (upper[2] - lower[2]) * t), 1, 99)
			break
		end
	end
	return percentile, inverseNormalCdf(percentile / 100)
end

return Percentile
