--!strict
-- Noillirk's shared scoring ladder, ordered from lowest to highest.
-- One rule everywhere: points x METERS_PER_POINT = metres.
-- At 3 m/pt a strong 7-prompt run totals ~1,200–2,100 m (Jet Stream = 192 m, Sky High = 300 m).

export type Mode = "Crowd" | "Rare"
export type Tier = { name: string, rarity: string, points: number, meters: number }

local METERS_PER_POINT = 3

local function tier(name: string, rarity: string, points: number): Tier
	return { name = name, rarity = rarity, points = points, meters = points * METERS_PER_POINT }
end

local tiers: { Tier } = {
	tier("Grounded", "Common", 4),
	tier("Treetop", "Uncommon", 8),
	tier("Kite", "Rare", 16),
	tier("Cloud Nine", "Epic", 32),
	tier("Jet Stream", "Legendary", 64),
	tier("Sky High", "Mythic", 100),
}

local Scoring = {
	Tiers = tiers,
	MetersPerPoint = METERS_PER_POINT,
	-- Canonical rarity hex colors shared across prompt progress squares, reveal UI, and ladder info.
	TierColors = {
		["Sky High"] = "#F4C542",
		["Jet Stream"] = "#FF5A5F",
		["Cloud Nine"] = "#5CE1E6",
		Kite = "#5AD47A",
		Treetop = "#6CAEFF",
		Grounded = "#A0A8B8",
		Miss = "#57323C",
	},
}

function Scoring.colorHex(tierName: string?): string
	return Scoring.TierColors[tierName or ""] or Scoring.TierColors.Miss
end

-- Called only for a matched board entry; rank starts at 1 (most common). Share is unused: tiers are
-- rank-based. Crowd rewards the most common answers, Rare mirrors the board so the rarest listed answer
-- is Sky High. Position 1 = Sky High, 2-4 Jet Stream, 5-9 Cloud Nine; the rest split evenly into
-- Kite, Treetop and Grounded.
function Scoring.tier(mode: Mode, _share: number, rank: number, count: number): Tier
	local position = if mode == "Rare" then count - rank + 1 else rank
	if position <= 1 then
		return tiers[6]
	elseif position <= 4 then
		return tiers[5]
	elseif position <= 9 then
		return tiers[4]
	end
	local lower = math.max(1, count - 9)
	local third = math.ceil(lower / 3)
	local index = position - 9
	return if index <= third then tiers[3] elseif index <= 2 * third then tiers[2] else tiers[1]
end

function Scoring.awardedLift(tierValue: Tier, altitude: number, ceiling: number): number
	return math.min(tierValue.meters, math.max(0, ceiling - altitude))
end

function Scoring.titleFromCounts(mode: Mode, counts: { [string]: number }): string
	local total = 0
	for _, count in counts do
		total += count
	end
	local top = counts["Sky High"] or 0
	local bottom = (counts.Grounded or 0) + (counts.Treetop or 0)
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
