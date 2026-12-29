--!strict
-- lune run tests/Tops.spec
-- The TOP 100 rules: what counts, when a season starts again, how rows are saved and sorted, and the line under YOU.
local fs = require("@lune/fs")
local Tops = require("../src/shared/Tops")

local new = { rp = 150, matches = 0, season = "2026-12" }
local record = Tops.read(nil, "2026-12", new)
assert(record.time == 0 and record.robux == 0 and record.rank == 0 and record.season.key == "2026-12")

-- Both counts grow together; a new month empties only its own.
Tops.add(record, "time", 7199.5)
Tops.add(record, "trues", 1)
Tops.add(record, "robux", 80)
Tops.add(record, "robux", -5)
Tops.add(record, "robux", 0)
for _, period in Tops.PERIODS do
	assert(Tops.value(record, new, "time", period) == 119)
	assert(Tops.value(record, new, "true", period) == 1)
	assert(Tops.value(record, new, "robux", period) == 80)
	assert(Tops.value(record, new, "rank", period) == 0, "nobody is ranked without a match")
end
Tops.roll(record, "2026-12", 0)
assert(record.season.robux == 80)
Tops.roll(record, "2027-01", 4)
assert(Tops.value(record, new, "robux", "season") == 0 and Tops.value(record, new, "robux", "all") == 80)

-- A season's Ranked points need a match in that season.
local ranked = { rp = 900, matches = 4, season = "2027-01" }
assert(Tops.value(record, ranked, "rank", "season") == 0)
ranked.matches = 5
assert(Tops.value(record, ranked, "rank", "season") == 900)

-- Saved and read back it is the same; players from before the boards keep their Ranked points.
local again = Tops.read(record, "2027-01", ranked)
assert(again.trues == 1 and again.robux == 80 and again.season.matches == 4 and again.rank == 900)
local old = Tops.read(nil, "2026-12", { rp = 640, matches = 9, season = "2026-12" })
assert(old.rank == 640 and Tops.value(old, { rp = 640, matches = 9 }, "rank", "season") == 640)
local back = Tops.read(nil, "2026-12", { rp = 640, matches = 9, season = "2026-10" })
assert(back.rank == 640 and Tops.value(back, { rp = 504, matches = 9 }, "rank", "season") == 0)
local odd = Tops.read(
	{ time = 0 / 0, robux = -4, trues = "9", passes = { a = 1, b = true }, season = { key = 4 } },
	"2026-12",
	new
)
assert(odd.time == 0 and odd.robux == 0 and odd.trues == 0 and odd.passes.b and not odd.passes.a)

-- Every pet in the game can be saved with a row, and a row sorts by its score.
local config = fs.readFile("src/shared/Config.luau")
local pets = config:sub(config:find("Mascots = {", 1, true) :: number, config:find("Emotes = {", 1, true))
local count = 0
for id in pets:gmatch('\n\t\t\tid = "(%w+)"') do
	count += 1
	assert(table.find(Tops.PETS, id), id .. " is missing in Tops.PETS (add it at the end)")
	local value, pet = Tops.unpack(Tops.pack(12345, id))
	assert(value == 12345 and pet == id)
end
assert(count == #Tops.PETS and count == 39, count)
assert(Tops.pack(11, "Capybara") > Tops.pack(10, "TungTungSahur"))
assert(select(2, Tops.unpack(10 * 1000 + 999)) == "Capybara")
assert(#Tops.store("robux", "season", "2026-12") <= 50)
assert(Tops.store("time", "season", "2026-12") ~= Tops.store("time", "season", "2027-01"))
assert(Tops.store("time", "all", "2026-12") == Tops.store("time", "all", "2027-01"))

-- The newest number of a player wins, zeros stay off, and there are never more than a hundred.
local saved = {}
for i = 1, 100 do
	saved[i] = { userId = i, name = "P" .. i, value = 1000 - i, pet = "Owl" }
end
local rows = Tops.merge(saved, {
	{ userId = 50, name = "P50", value = 5000, pet = "Snail" },
	{ userId = 200, name = "New", value = 0, pet = "Snail" },
	{ userId = 201, name = "Two", value = 5000, pet = "Snail" },
})
assert(#rows == 100 and rows[1].userId == 50 and rows[2].userId == 201 and rows[3].userId == 1)
assert(#Tops.merge({}, {}) == 0)

-- Words.
assert(
	Tops.say("time", 59) == "59 MIN"
		and Tops.say("time", 61) == "1 H"
		and Tops.say("time", 89160) == "1,486 H"
)
assert(Tops.say("rank", 999) == "999" and Tops.say("robux", 1234567) == "1,234,567")
assert(Tops.brief("rank", 999) == "999" and Tops.brief("rank", 61399) == "61.3K", "A small plate rounds down")
assert(
	Tops.brief("robux", 11613419) == "11.61M" and Tops.brief("time", 60 * 12345) == "12.3K H",
	"Millions, hours"
)
local place, words = Tops.next("rank", rows, 1, 999)
assert(place == 3 and words == "4,002 PTS MORE TO PASS TWO", words)
place, words = Tops.next("time", rows, 50, 5000)
assert(place == 1 and words == "LEVEL WITH TWO", words)
place, words = Tops.next("true", rows, 999, 3)
assert(place == nil and words == "899 MORE FOR THE TOP 100", words)
place, words = Tops.next("time", rows, 999, 3)
assert(words == "15 H MORE FOR THE TOP 100", words)
place, words = Tops.next("time", {}, 999, 3)
assert(place == nil and words == "KEEP PLAYING TO TAKE #1")
place, words = Tops.next("rank", { rows[1] }, 999, 3)
assert(place == nil and words == "PLAY A RANKED GAME TO GET ON")
assert(select(2, Tops.next("rank", { rows[1] }, 50, 3)) == "YOU ARE THE FIRST ONE HERE")
assert(
	Tops.left(2 * 86400 + 3 * 3600 + 59) == "2D 3H"
		and Tops.left(3700) == "1H 1M"
		and Tops.left(-5) == "0H 0M"
)
print("Tops: counting, seasons, saving, sorting and words are right")
