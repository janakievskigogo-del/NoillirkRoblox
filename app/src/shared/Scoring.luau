--!strict
-- Noillirk's shared scoring ladder, ordered from lowest to highest.
-- Points are exact per tier; metres come from AltitudeCurve (cumulative effective points -> altitude),
-- so the same answer lifts a few metres in the forest and thousands near the stratosphere.

export type Mode = "Crowd" | "Rare"
export type Tier = { name: string, rarity: string, points: number, surge: number }

local function tier(name: string, rarity: string, points: number, surge: number?): Tier
	return { name = name, rarity = rarity, points = points, surge = surge or 1 }
end

local tiers: { Tier } = {
	tier("Grounded", "Common", 4),
	tier("Treetop", "Uncommon", 8),
	tier("Kite", "Rare", 16),
	tier("Cloud Nine", "Epic", 32),
	tier("Jet Stream", "Legendary", 64),
	tier("Sky High", "Mythic", 100),
	-- Ultra-rare 7th tier: the #1 answer when it also holds >= TRUE_SHARE% of the survey.
	tier("True Noillirk", "Prismatic", 150, 1.5),
}
local TRUE_SHARE = 60

local Scoring = {
	Tiers = tiers,
	TrueShare = TRUE_SHARE,
	-- Canonical rarity hex colors shared across prompt progress squares, reveal UI, and ladder info.
	TierColors = {
		["True Noillirk"] = "#FFE680",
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

-- Called only for a matched board entry; rank starts at 1 (most common). Tiers are rank-based.
-- Crowd rewards the most common answers, Rare mirrors the board so the rarest listed answer is Sky
-- High. Position 1 = Sky High (True Noillirk when it is the #1 answer with >= TRUE_SHARE% share),
-- 2-4 Jet Stream, 5-9 Cloud Nine; the rest split evenly into Kite, Treetop and Grounded.
function Scoring.tier(mode: Mode, share: number, rank: number, count: number): Tier
	local position = if mode == "Rare" then count - rank + 1 else rank
	if position <= 1 then
		return if rank == 1 and share >= TRUE_SHARE then tiers[7] else tiers[6]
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

-- Consensus / sub-rank weight (0.85x-1.25x) on a matched answer's effective points: half from where the
-- answer sits inside its tier's rank band (best spot = 1), half from its survey share (Crowd: higher
-- agreement; Rare: rarer). Single-slot Sky High scores its band half as neutral.
function Scoring.weight(mode: Mode, share: number, rank: number, count: number): number
	local position = if mode == "Rare" then count - rank + 1 else rank
	local lower = math.max(1, count - 9)
	local third = math.ceil(lower / 3)
	local first, last
	if position <= 1 then
		first, last = 1, 1
	elseif position <= 4 then
		first, last = 2, 4
	elseif position <= 9 then
		first, last = 5, 9
	else
		local index = position - 9
		local band = if index <= third then 0 elseif index <= 2 * third then 1 else 2
		first = 10 + band * third
		last = if band == 2 then math.max(first, count) else first + third - 1
	end
	local place = if last > first then 1 - (position - first) / (last - first) else 0.5
	local consensus = if mode == "Rare"
		then math.clamp(1 - share / 10, 0, 1)
		else math.clamp(share / 40, 0, 1)
	return 0.85 + 0.4 * (0.5 * math.clamp(place, 0, 1) + 0.5 * consensus)
end

function Scoring.titleFromCounts(mode: Mode, counts: { [string]: number }): string
	local total = 0
	for _, count in counts do
		total += count
	end
	local top = (counts["Sky High"] or 0) + (counts["True Noillirk"] or 0)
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
