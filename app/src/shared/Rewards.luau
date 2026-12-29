--!strict
-- What the Rewards window gives and how far a player is with it. The server decides and pays (RewardService); the
-- client reads the same tables to draw. Days change at 00:00 UTC.

-- double: seconds of 2x Feathers.
export type Prize = { feathers: number?, hints: number?, skips: number?, egg: boolean?, double: number? }
export type Record = {
	day: number, -- the UTC day `seconds` and `taken` belong to
	seconds: number, -- time played that day, over every visit
	taken: { number }, -- playtime prizes taken that day, by their place in PLAY
	gifts: number, -- daily prizes taken, ever
	giftDay: number, -- the UTC day of the last one
	group: boolean, -- the group gift has been taken
	double: number, -- seconds of 2x Feathers left; they only run while the player is in the game
}

local Rewards = {}

local DAY = 86400

-- Playtime: `at` is seconds played today.
Rewards.PLAY = {
	{ at = 60, prize = { feathers = 250 } },
	{ at = 180, prize = { feathers = 500 } },
	{ at = 300, prize = { hints = 1 } },
	{ at = 480, prize = { feathers = 750 } },
	{ at = 720, prize = { feathers = 1000 } },
	{ at = 960, prize = { skips = 1 } },
	{ at = 1200, prize = { feathers = 1500 } },
	{ at = 1500, prize = { hints = 2 } },
	{ at = 1800, prize = { feathers = 2000 } },
	{ at = 2400, prize = { skips = 2 } },
	{ at = 3000, prize = { feathers = 3000 } },
	{ at = 3600, prize = { feathers = 5000 } },
} :: { { at: number, prize: Prize } }

-- Daily: one a day, then from the start again. A missed day keeps its place.
Rewards.DAYS = {
	{ feathers = 1000 },
	{ feathers = 2000 },
	{ hints = 3 },
	{ feathers = 4000 },
	{ feathers = 5000 },
	{ skips = 3 },
	{ feathers = 7000, egg = true },
} :: { Prize }

Rewards.GROUP = { double = 600, hints = 3 } :: Prize

-- The daily egg hatches a pet its player does not have yet, by rarity. It stays with them: such a pet cannot be traded.
Rewards.EGG = { GROUNDED = 50, TREETOP = 30, KITE = 17, ["CLOUD NINE"] = 3 } :: { [string]: number }

-- Every friend in the server adds this share to the Feathers of a climb.
Rewards.FRIEND_SHARE = 0.1
Rewards.FRIENDS_MOST = 3

function Rewards.friendShare(friends: number): number
	return math.clamp(friends, 0, Rewards.FRIENDS_MOST) * Rewards.FRIEND_SHARE
end

function Rewards.today(now: number): number
	return math.floor(now / DAY)
end

function Rewards.untilTomorrow(now: number): number
	return DAY - now % DAY
end

local function whole(value: any, most: number): number
	return if type(value) == "number"
			and value >= 0
			and value < math.huge
		then math.min(math.floor(value), most)
		else 0
end

-- A saved record, or an empty one.
function Rewards.read(raw: any): Record
	local saved = if type(raw) == "table" then raw else {}
	local taken = {}
	if type(saved.taken) == "table" then
		for _, index in saved.taken do
			if Rewards.PLAY[index] and not table.find(taken, index) then
				table.insert(taken, index)
			end
		end
	end
	return {
		day = whole(saved.day, 1e6),
		seconds = whole(saved.seconds, DAY),
		taken = taken,
		gifts = whole(saved.gifts, 1e6),
		giftDay = whole(saved.giftDay, 1e6),
		group = saved.group == true,
		double = whole(saved.double, 3600),
	}
end

-- Adds time played up to `now`. A new day starts from nothing.
function Rewards.play(record: Record, seconds: number, now: number)
	record.double = math.max(0, record.double - math.max(0, seconds))
	local today = Rewards.today(now)
	if record.day ~= today then
		record.day, record.seconds, record.taken = today, 0, {}
		seconds = math.min(seconds, now % DAY)
	end
	record.seconds = math.min(DAY, record.seconds + math.max(0, seconds))
end

function Rewards.playReady(taken: { number }, seconds: number, index: number): boolean
	local step = Rewards.PLAY[index]
	return step ~= nil and seconds >= step.at and not table.find(taken, index)
end

-- The day waiting (or next), whether it can be taken now, and how many of this week's are behind it.
function Rewards.gift(record: Record, now: number): (number, boolean, number)
	local ready = Rewards.today(now) > record.giftDay
	local done = record.gifts % #Rewards.DAYS
	if done == 0 and record.gifts > 0 and not ready then
		done = #Rewards.DAYS
	end
	return done % #Rewards.DAYS + 1, ready, done
end

return Rewards
