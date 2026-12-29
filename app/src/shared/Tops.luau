--!strict
-- The TOP 100 boards: which numbers a player collects, this month and since the start, and how rows are saved, sorted
-- and read. Pure functions, shared by the server (TopService counts and saves) and the client (Screens/Leaders draws).

export type Row = { userId: number, name: string, value: number, pet: string }
-- What a player has collected. The season is a calendar month (UTC), the same one Ranked uses.
export type Count = { time: number, trues: number, robux: number }
export type Record = {
	time: number, -- seconds played
	trues: number, -- True Noillirk answers
	robux: number,
	rank: number, -- the best RP ever
	passes: { [string]: boolean }, -- game passes whose price is in `robux`
	season: { key: string, time: number, trues: number, robux: number, matches: number },
}

local Tops = {}

Tops.BOARDS = { "rank", "time", "true", "robux" }
Tops.PERIODS = { "season", "all" }
Tops.SIZE = 100

-- Saved with every row as its place in this list: only ever add to the end.
Tops.PETS = {
	"Capybara",
	"Krill",
	"SkyFrog",
	"Snail",
	"Ladybug",
	"Squirrel",
	"Bumblebee",
	"Balloon",
	"Monarch",
	"MossTurtle",
	"HotAirBalloon",
	"Dragonfly",
	"Owl",
	"NimbusAlpaca",
	"Macaw",
	"GoldenEagle",
	"Stork",
	"Airship",
	"JellyPuff",
	"Axolotl",
	"CloudShiba",
	"PrismOwl",
	"Satellite",
	"Thundercloud",
	"FlyingSaucer",
	"Albatross",
	"SolarKoi",
	"Phoenix",
	"SkyWhale",
	"SkyDragon",
	"CometGecko",
	"BoneDragon",
	"StarAngler",
	"RedBalloon",
	"MoonFisher",
	"VoidCore",
	"NoillirkPrime",
	"AstralSovereign",
	"TungTungSahur",
}
local SLOTS = 1000

local function whole(value: any): number
	return if type(value) == "number"
			and value == value
			and value >= 0
			and value < 1e12
		then math.floor(value)
		else 0
end

-- Reads a saved record defensively. season: this month; ranked: the player's Ranked record as it was saved.
function Tops.read(raw: any, season: string, ranked: { rp: number, matches: number, season: string }): Record
	local from = if type(raw) == "table" then raw else {}
	local old = if type(from.season) == "table" then from.season else {}
	local known = type(old.key) == "string" and #old.key == 7
	local passes = {}
	if type(from.passes) == "table" then
		for name, counted in from.passes do
			if type(name) == "string" and #name <= 40 and counted == true then
				passes[name] = true
			end
		end
	end
	return {
		time = whole(from.time),
		trues = whole(from.trues),
		robux = whole(from.robux),
		rank = math.max(whole(from.rank), if ranked.matches > 0 then ranked.rp else 0),
		passes = passes,
		season = {
			key = if known then old.key else season,
			time = whole(old.time),
			trues = whole(old.trues),
			robux = whole(old.robux),
			-- Ranked matches played before this season began. Nobody counted them before these boards existed.
			matches = if known
				then whole(old.matches)
				elseif ranked.season == season then 0
				else ranked.matches,
		},
	}
end

-- A new month starts at nothing; everything collected since the start stays.
function Tops.roll(record: Record, season: string, matches: number)
	if record.season.key ~= season then
		record.season = { key = season, time = 0, trues = 0, robux = 0, matches = matches }
	end
end

function Tops.add(record: Record, what: "time" | "trues" | "robux", amount: number)
	if amount > 0 and amount < 1e9 then
		for _, count in { record, record.season } :: { any } do
			count[what] += amount
		end
	end
end

-- A player's number on one board. Time counts in minutes. Ranked shows this season's points only after a match in it.
function Tops.value(
	record: Record,
	ranked: { rp: number, matches: number },
	board: string,
	period: string
): number
	local season = period == "season"
	if board == "rank" then
		return if season
			then (if ranked.matches > record.season.matches then ranked.rp else 0)
			else record.rank
	end
	local from: Count = if season then record.season else record
	return if board == "time" then from.time // 60 elseif board == "true" then from.trues else from.robux
end

-- The store of one board; a season's has its month in the name.
function Tops.store(board: string, period: string, season: string): string
	return `NoillirkTop_{board}_{if period == "season" then season else "all"}`
end

-- One whole number holds the score and the pet, and still sorts by score.
function Tops.pack(value: number, pet: string): number
	return math.floor(value) * SLOTS + (table.find(Tops.PETS, pet) or 1)
end
function Tops.unpack(saved: number): (number, string)
	return saved // SLOTS, Tops.PETS[saved % SLOTS] or Tops.PETS[1]
end

-- Saved rows with everyone in this server on top of them (their numbers are newer), best first.
function Tops.merge(saved: { Row }, live: { Row }): { Row }
	local byId: { [number]: Row } = {}
	for _, row in saved do
		byId[row.userId] = row
	end
	for _, row in live do
		byId[row.userId] = row
	end
	local list: { Row } = {}
	for _, row in byId do
		if row.value > 0 then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a, b)
		return if a.value == b.value then a.userId < b.userId else a.value > b.value
	end)
	for i = #list, Tops.SIZE + 1, -1 do
		list[i] = nil
	end
	return list
end

local function comma(value: number): string
	local text = tostring(math.floor(value))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return if out:sub(1, 1) == "," then out:sub(2) else out
end

-- A number as its board says it. Playing time turns to hours after the first one.
function Tops.say(board: string, value: number): string
	if board ~= "time" then
		return comma(value)
	elseif value < 60 then
		return `{value} MIN`
	end
	return comma(value // 60) .. " H"
end

-- The same for a small plate: "61.3K", "1.24M". Never more than the player has.
function Tops.brief(board: string, value: number): string
	local count = if board == "time" then value // 60 else value
	if count < 1000 then
		return Tops.say(board, value)
	end
	local words = if count >= 1e6 then `{count // 1e4 / 100}M` else `{count // 100 / 10}K`
	return if board == "time" then words .. " H" else words
end

-- How far it is to `value` more. Hours round up: with "3 H MORE" three hours are always enough.
local function far(board: string, value: number): string
	if board == "rank" then
		return comma(value) .. " PTS"
	elseif board ~= "time" then
		return comma(value)
	elseif value < 60 then
		return `{value} MIN`
	end
	return comma(math.ceil(value / 60)) .. " H"
end

local FIRST = {
	rank = "PLAY A RANKED GAME TO TAKE #1",
	time = "KEEP PLAYING TO TAKE #1",
	["true"] = "FIND A TRUE NOILLIRK TO TAKE #1",
	robux = "BE THE FIRST ONE",
}
-- Where a player stands and what comes next: their place (nil outside the 100) and one line of words.
function Tops.next(board: string, rows: { Row }, userId: number, value: number): (number?, string)
	if #rows == 0 then
		return nil, FIRST[board]
	end
	for i, row in rows do
		if row.userId == userId then
			if i > 1 then
				local above = rows[i - 1]
				return i, `{far(board, above.value - row.value + 1)} MORE TO PASS {string.upper(above.name)}`
			elseif rows[2] and rows[2].value == row.value then
				return i, `LEVEL WITH {string.upper(rows[2].name)}`
			elseif rows[2] then
				return i, `{far(board, row.value - rows[2].value)} AHEAD OF {string.upper(rows[2].name)}`
			end
			return i, "YOU ARE THE FIRST ONE HERE"
		end
	end
	if #rows < Tops.SIZE then
		return nil,
			if board == "rank"
				then "PLAY A RANKED GAME TO GET ON"
				elseif board == "true" then "FIND A TRUE NOILLIRK TO GET ON"
				else "KEEP PLAYING TO GET ON"
	end
	return nil, `{far(board, rows[#rows].value - value + 1)} MORE FOR THE TOP {Tops.SIZE}`
end

-- "11D 6H", "6H 20M" on the last day.
function Tops.left(seconds: number): string
	local minutes = math.max(0, seconds // 60)
	local days, hours = minutes // 1440, minutes // 60 % 24
	return if days > 0 then `{days}D {hours}H` else `{hours}H {minutes % 60}M`
end

return Tops
