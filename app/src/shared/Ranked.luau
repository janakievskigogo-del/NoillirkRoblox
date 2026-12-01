--!strict
-- Noillirk Ranked: the 7-tier ladder, RP math, demotion shield, placements and monthly seasons.
-- Pure functions only, shared by the server (authoritative) and the client (display).

export type Tier = { id: string, name: string, min: number, color: string, emblem: string }
export type Record = {
	rp: number,
	placements: number, -- placement matches played, up to PLACEMENTS
	season: string, -- "YYYY-MM" (UTC) the RP and wins belong to
	peak: number, -- highest tier index reached this season
	wins: { number }, -- wins earned while in each tier this season (index = tier)
	shield: boolean, -- one demotion shield after entering a new tier
	lastRewardedSeason: string,
	matches: number,
	won: number,
	trophies: { string }, -- season reward items earned (titles, banners, emotes, skins)
}
export type Reward = { feathers: number, items: { string } }
export type Claim = { season: string, tier: number, feathers: number, items: { string }, rp: number }

local Ranked = {}

Ranked.START_RP = 150
Ranked.PLACEMENTS = 3
Ranked.FORFEIT_RP = 25
Ranked.WINS_FOR_REWARD = 10
Ranked.ROUNDS = 7
Ranked.SECONDS = 25
Ranked.WINDOW_START = 150
Ranked.WINDOW_MAX = 500
Ranked.WINDOW_STEP_SECONDS = 8

Ranked.Tiers = {
	{ id = "BREEZE", name = "Breeze", min = 0, color = "#7DD3FC", emblem = "Leaf" },
	{ id = "CLOUD", name = "Cloud", min = 300, color = "#E2E8F0", emblem = "Cloud" },
	{ id = "STRATOSPHERE", name = "Stratosphere", min = 600, color = "#94A3B8", emblem = "Peak" },
	{ id = "AURORA", name = "Aurora", min = 900, color = "#FACC15", emblem = "Wings" },
	{ id = "LUNAR", name = "Lunar", min = 1200, color = "#FDE68A", emblem = "Moon" },
	{ id = "SUPERNOVA", name = "Supernova", min = 1500, color = "#FB923C", emblem = "Nova" },
	{ id = "TRUE NOILLIRK", name = "True Noillirk", min = 1800, color = "#EC4899", emblem = "Crown" },
} :: { Tier }

Ranked.Rewards = {
	{ feathers = 1000, items = { "Breeze Climber Title" } },
	{ feathers = 2500, items = { "Cloud Trail Banner" } },
	{ feathers = 5000, items = { "Stratosphere Voyager Banner", "Stratosphere Emote" } },
	{ feathers = 10000, items = { "Aurora Sovereign Animated Banner", "Aurora Emote" } },
	{ feathers = 20000, items = { "Lunar Champion Animated Banner", "Lunar Mascot Skin" } },
	{ feathers = 40000, items = { "Supernova Legend Animated Banner", "Supernova Mascot" } },
	{
		feathers = 100000,
		items = { "True Noillirk Grandmaster Prismatic Banner", "True Noillirk Season Mascot" },
	},
} :: { Reward }

local ROMAN = { "I", "II", "III" }

-- Tier index (1..7) for an RP value.
function Ranked.tierIndex(rp: number): number
	for i = #Ranked.Tiers, 1, -1 do
		if rp >= Ranked.Tiers[i].min then
			return i
		end
	end
	return 1
end

-- Division 1..3 inside tiers 1-6 (I is the lowest); 0 for the Apex tier.
function Ranked.division(rp: number): number
	local i = Ranked.tierIndex(rp)
	if i == #Ranked.Tiers then
		return 0
	end
	return math.clamp(math.floor((rp - Ranked.Tiers[i].min) / 100) + 1, 1, 3)
end

function Ranked.label(rp: number): string
	local tier = Ranked.Tiers[Ranked.tierIndex(rp)]
	local division = Ranked.division(rp)
	return if division == 0 then tier.id else `{tier.id} {ROMAN[division]}`
end

-- Progress through the current division: (from, to, fraction). The Apex tier fills per 100 RP.
function Ranked.progress(rp: number): (number, number, number)
	local i = Ranked.tierIndex(rp)
	local from = if Ranked.division(rp) == 0
		then Ranked.Tiers[i].min + math.floor((rp - Ranked.Tiers[i].min) / 100) * 100
		else Ranked.Tiers[i].min + (Ranked.division(rp) - 1) * 100
	local to = from + 100
	return from, to, math.clamp((rp - from) / 100, 0, 1)
end

-- Matchmaking RP window after waiting `seconds`: +-150, widening every 8 s, +-500 from 24 s.
function Ranked.window(seconds: number): number
	local steps = math.floor(math.max(seconds, 0) / Ranked.WINDOW_STEP_SECONDS)
	if steps >= 3 then
		return Ranked.WINDOW_MAX
	end
	return Ranked.WINDOW_START + steps * (Ranked.WINDOW_MAX - Ranked.WINDOW_START) / 3
end

-- RP change for one finished match: win +22..+32, loss -14..-22, scaled by the opponent's RP.
-- result: "win" | "loss" | "draw". Placement matches count double so new players calibrate fast.
function Ranked.delta(rp: number, opponentRp: number, result: string, placement: boolean?): number
	local gap = opponentRp - rp
	local value = if result == "win"
		then 27 + math.clamp(math.round(gap / 40), -5, 5)
		elseif result == "loss" then -(18 - math.clamp(math.round(gap / 40), -4, 4))
		else 0
	return if placement then value * 2 else value
end

local function seasonKey(t: number): string
	return os.date("!%Y-%m", t) :: string
end
Ranked.seasonKey = seasonKey

-- Seconds until the current UTC month ends.
function Ranked.secondsLeft(t: number): number
	-- Pure UTC arithmetic: os.time() would read a date table as local time.
	local d = os.date("!*t", t) :: any
	local leap = d.year % 4 == 0 and (d.year % 100 ~= 0 or d.year % 400 == 0)
	local days = ({ 31, if leap then 29 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 })[d.month]
	return (days - d.day) * 86400 + 86400 - (d.hour * 3600 + d.min * 60 + d.sec)
end

function Ranked.new(season: string): Record
	return {
		rp = Ranked.START_RP,
		placements = 0,
		season = season,
		peak = Ranked.tierIndex(Ranked.START_RP),
		wins = { 0, 0, 0, 0, 0, 0, 0 },
		shield = false,
		lastRewardedSeason = "",
		matches = 0,
		won = 0,
		trophies = {},
	}
end

-- Reads a stored record defensively (DataStore values are untrusted shapes).
function Ranked.read(raw: any, season: string): Record
	local record = Ranked.new(season)
	if type(raw) ~= "table" then
		return record
	end
	local function int(value: any, fallback: number): number
		return if type(value) == "number"
				and value == value
				and value >= 0
				and value < 1e9
			then math.floor(value)
			else fallback
	end
	record.rp = int(raw.rp, Ranked.START_RP)
	record.placements = math.min(int(raw.placements, 0), Ranked.PLACEMENTS)
	record.season = if type(raw.season) == "string" and #raw.season == 7 then raw.season else season
	record.peak = math.clamp(int(raw.peak, Ranked.tierIndex(record.rp)), 1, #Ranked.Tiers)
	if type(raw.wins) == "table" then
		for i = 1, #Ranked.Tiers do
			record.wins[i] = int(raw.wins[i], 0)
		end
	end
	record.shield = raw.shield == true
	record.lastRewardedSeason = if type(raw.lastRewardedSeason) == "string"
		then raw.lastRewardedSeason
		else ""
	record.matches, record.won = int(raw.matches, 0), int(raw.won, 0)
	if type(raw.trophies) == "table" then
		for _, item in raw.trophies do
			if type(item) == "string" and #item <= 60 and not table.find(record.trophies, item) then
				table.insert(record.trophies, item)
			end
		end
	end
	return record
end

-- Applies one match result to the record in place. Returns (delta, promoted, shieldUsed).
function Ranked.apply(record: Record, delta: number, won: boolean): (number, boolean, boolean)
	local before = record.rp
	local fromTier = Ranked.tierIndex(before)
	local target = math.max(0, before + delta)
	local shieldUsed = false
	if Ranked.tierIndex(target) < fromTier and record.shield then
		-- One-match demotion shield after entering a tier: hold at the tier floor instead.
		target, record.shield, shieldUsed = Ranked.Tiers[fromTier].min, false, true
	end
	record.rp = target
	record.matches += 1
	record.placements = math.min(record.placements + 1, Ranked.PLACEMENTS)
	if won then
		record.won += 1
		record.wins[fromTier] += 1
	end
	local toTier = Ranked.tierIndex(target)
	local promoted = toTier > fromTier
		or Ranked.division(target) > Ranked.division(before) and toTier == fromTier
	if toTier > fromTier then
		record.shield = true
	end
	record.peak = math.max(record.peak, toTier)
	return target - before, promoted, shieldUsed
end

-- Season reward tier earned: the highest tier with 10 wins at that tier or above (0 = none).
function Ranked.earnedTier(record: Record): number
	local total = 0
	for i = #Ranked.Tiers, 1, -1 do
		total += record.wins[i] or 0
		if total >= Ranked.WINS_FOR_REWARD then
			return i
		end
	end
	return 0
end

-- Soft reset: keep everything up to 300 RP, plus 60% of the RP above it.
function Ranked.softReset(rp: number): number
	return if rp <= 300 then rp else 300 + math.floor((rp - 300) * 0.6)
end

-- Rolls a record into the current season. Pays the old season's reward once (never twice, even if
-- months were skipped) and returns the claim to show, or nil when nothing was earned.
function Ranked.rollSeason(record: Record, current: string): Claim?
	if record.season == current then
		return nil
	end
	local claim: Claim? = nil
	local tier = Ranked.earnedTier(record)
	if tier > 0 and record.lastRewardedSeason ~= record.season then
		local reward = Ranked.Rewards[tier]
		for _, item in reward.items do
			local name = `{item} ({record.season})`
			if not table.find(record.trophies, name) then
				table.insert(record.trophies, name)
			end
		end
		claim =
			{ season = record.season, tier = tier, feathers = reward.feathers, items = reward.items, rp = 0 }
	end
	record.lastRewardedSeason = record.season
	record.rp = Ranked.softReset(record.rp)
	record.season = current
	record.wins = { 0, 0, 0, 0, 0, 0, 0 }
	record.peak = Ranked.tierIndex(record.rp)
	record.shield = false
	if claim then
		claim.rp = record.rp
	end
	return claim
end

return Ranked
