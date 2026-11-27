--!strict
-- Noillirk's shared scoring ladder, ordered from lowest to highest.

export type Mode = "Crowd" | "Rare"
export type Tier = { name: string, points: number, meters: number }

local tiers: { Tier } = {
	{ name = "Breeze", points = 10, meters = 100 },
	{ name = "Cloud", points = 15, meters = 150 },
	{ name = "Stratosphere", points = 30, meters = 300 },
	{ name = "Aurora", points = 60, meters = 600 },
	{ name = "Lunar", points = 85, meters = 850 },
	{ name = "Supernova", points = 100, meters = 1000 },
}

local Scoring = { Tiers = tiers }

-- Called only for a matched board entry. Share is a percentage, and rank starts at 1.
function Scoring.tier(mode: Mode, share: number, rank: number, count: number): Tier
	if mode == "Rare" then
		if rank == count then
			return tiers[6]
		elseif share >= 25 then
			return tiers[1]
		elseif share >= 12 then
			return tiers[2]
		elseif share >= 6 then
			return tiers[3]
		elseif share >= 3 then
			return tiers[4]
		elseif share >= 1.5 then
			return tiers[5]
		end
		return tiers[6]
	end
	if rank <= 3 then
		return tiers[7 - rank]
	elseif rank <= 5 then
		return tiers[3]
	elseif rank <= 8 then
		return tiers[2]
	end
	return tiers[1]
end

function Scoring.awardedLift(tier: Tier, altitude: number, ceiling: number): number
	return math.min(tier.meters, math.max(0, ceiling - altitude))
end

function Scoring.titleFromCounts(mode: Mode, counts: { [string]: number }): string
	local total = 0
	for _, count in counts do
		total += count
	end
	local top = counts.Supernova or 0
	local bottom = counts.Breeze or 0
	local titles = if mode == "Crowd"
		then { "Hive Mind", "Crowd Surfer", "Good Instincts", "Wanderer", "Free Spirit" }
		else { "Unicorn Hunter", "Trailblazer", "Off the Path", "Middle Ground", "Follower" }
	if top >= 3 then
		return titles[1]
	elseif top >= 2 then
		return titles[2]
	elseif total > 0 and bottom / total < 0.3 then
		return titles[3]
	elseif total > 0 and bottom / total < 0.6 then
		return titles[4]
	end
	return titles[5]
end

return Scoring
