--!strict
-- lune run tests/FuzzyMatcher.spec
local F = require("../src/shared/FuzzyMatcher")
local board = F.parseBoard(
	"Golden Gate/golden gate bridge:50|Brussels sprouts/sprouts:20|Strawberry:10|Mitochondria:8|Cat:5|Hot dog:4|Ice cream:3"
)
local function rank(s: string): number?
	return (F.match(s, board))
end
local cases: { { any } } = {
	{ "golden gate", 1 },
	{ "The Golden Gate Bridge!", 1 },
	{ "goldn gate", 1 },
	{ "brussel sprouts", 2 },
	{ "Sprouts", 2 },
	{ "strawberries", 3 },
	{ "strawbery", 3 },
	{ "mitocondria", 4 },
	{ "mitochondira", 4 },
	{ "cats", 5 },
	{ "a cat", 5 },
	{ "HOT-DOG", 6 },
	{ "hotdog", 6 },
	{ "icecream", 7 },
	{ "crème ice", nil },
	{ "car", nil },
	{ "", nil },
	{ "   ", nil },
	{ "dog", nil },
	{ "gate", nil },
}
local fails = 0
for _, c in cases do
	local got = rank(c[1])
	if got ~= c[2] then
		print(`FAIL "{c[1]}": want {c[2]}, got {got}`)
		fails += 1
	end
end
-- Natural phrasing, shorthands and gibberish on other boards.
local phone = F.parseBoard(
	"Forgot to charge/plug in/dead battery:35|Played games all day/gaming:20|Watched videos:15|Old battery:10|Left the flashlight on/torch:8|Music:5|Cold weather/cold:4|Too many apps:3"
)
local devices = F.parseBoard(
	"PlayStation:30|Computer:20|Minecraft:12|Grand Theft Auto:9|YouTube:8|TikTok:6|Cristiano Ronaldo:5|McDonald's:4|Kentucky Fried Chicken:3|Basketball:2|Smartphone:1|Television:1|Xbox:1|Fortnite:1|Instagram:1"
)
local sports = F.parseBoard("Soccer:40|Football:25|Basketball:15|Tennis:10|Swimming/swim:6|Running/run:4")
local food = F.parseBoard("Pizza:30|Basil:20|Cookies/cookie:15|Strawberries:10|Pasta:8|Ice cream:5|Burger:3")
local phrased: { { any } } = {
	{ phone, "because he didn't charge it", 1 },
	{ phone, "didnt charge", 1 },
	{ phone, "never plugged it in", 1 },
	{ phone, "forgot his charger", 1 },
	{ phone, "he was playing games all day", 2 },
	{ phone, "the flashlight was left on", 5 },
	{ devices, "PS", 1 },
	{ devices, "ps5", 1 },
	{ devices, "PS4", 1 },
	{ devices, "pc", 2 },
	{ devices, "MC", 3 },
	{ devices, "gta", 4 },
	{ devices, "GTA 5", 4 },
	{ devices, "yt", 5 },
	{ devices, "tt", 6 },
	{ devices, "CR7", 7 },
	{ devices, "mcd", 8 },
	{ devices, "maccas", 8 },
	{ devices, "mcdonalds", 8 },
	{ devices, "mc donalds", 8 },
	{ devices, "KFC", 9 },
	{ devices, "bball", 10 },
	{ devices, "phone", 11 },
	{ devices, "cell", 11 },
	{ devices, "tv", 12 },
	{ devices, "xbox one", 13 },
	{ devices, "fn", 14 },
	{ devices, "ig", 15 },
	{ sports, "playing soccer", 1 },
	{ sports, "play football", 2 },
	{ sports, "i like swimming", 5 },
	{ sports, "running", 6 },
	{ food, "pizzza", 1 },
	{ food, "basill", 2 },
	{ food, "a cookie", 3 },
	{ food, "strawberry", 4 },
	{ phone, "asdfgh", nil },
	{ phone, "qwerty", nil },
	{ phone, "the", nil },
	{ phone, "because", nil },
	{ devices, "p", nil },
	{ sports, "it was", nil },
	{ sports, "dog", nil },
}
local memes = F.parseBoard(
	"6-7/six seven:20|Knee surgery/that feeling when knee surgery is tomorrow/blue grinch:15|Chill guy/just a chill guy:12|Tung Tung Tung Sahur/tung tung sahur/tung sahur:10|Smurf cat/we live we love we lie:8|Sketch/whats up brother:6|Costco guys/double chunk chocolate cookie/boom or doom:5|Low taper fade/massive:4|Toasters/toaster:3|Nintendo Switch:2|Aura/aura farming:1"
)
for _, c in
	{
		{ "6-7", 1 },
		{ "6 7", 1 },
		{ "6/7", 1 },
		{ "67", 1 },
		{ "six seven", 1 },
		{ "Six-Seven!", 1 },
		{ "that feeling when knee surgery is tomorrow", 2 },
		{ "knee surgery", 2 },
		{ "just a chill guy", 3 },
		{ "Tung Tung Tung Sahur", 4 },
		{ "tung tung sahur", 4 },
		{ "we live, we love, we lie", 5 },
		{ "what's up brother", 6 },
		{ "double chunk chocolate cookie", 7 },
		{ "toasters", 9 },
		{ "switch", 10 },
		{ "+1000 aura", 11 },
		{ "68", nil },
		{ "seven", nil },
	} :: { { any } }
do
	table.insert(phrased, { memes, c[1], c[2] })
end
-- Stemming, intent phrases and number words.
local fails2 = F.parseBoard(
	"Tripping/falling over:19|Getting caught:13|Crying in public:9|Losing a game/losing:7|Running late:5|Dropping your phone:2"
)
local villain = F.parseBoard("World domination/rule the world:19|Money:13|Destroy the hero:4|Snacks:2")
local numbers = F.parseBoard("41:20|21:10|100:8|3am:6|10 out of 10:5|24 7:4|6-7/six seven:3|First:2")
local charge = F.parseBoard("Forgot to charge:18|Broken charger:6|Old battery:4")
for _, c in
	{
		{ fails2, "fall down", 1 },
		{ fails2, "falling down", 1 },
		{ fails2, "tripping down", 1 },
		{ fails2, "tripped", 1 },
		{ fails2, "trip", 1 },
		{ fails2, "fell", 1 },
		{ fails2, "stumbled", 1 },
		{ fails2, "slipped", 1 },
		{ fails2, "wiped out", 1 },
		{ fails2, "got caught", 2 },
		{ fails2, "cried in public", 3 },
		{ fails2, "lost a game", 4 },
		{ fails2, "lose", 4 },
		{ fails2, "ran late", 5 },
		{ fails2, "dropped my phone", 6 },
		{ villain, "destroy Earth", 1 },
		{ villain, "destroy the world", 1 },
		{ villain, "take over the world", 1 },
		{ villain, "conquer the world", 1 },
		{ villain, "global domination", 1 },
		{ villain, "destroying the planet", 1 },
		{ villain, "destroy the hero", 3 },
		{ villain, "destroy", nil },
		{ charge, "didn't charge", 1 },
		{ charge, "because he didnt charge it", 1 },
		{ charge, "never charged", 1 },
		{ charge, "dead battery", 1 },
		{ charge, "no battery", 1 },
		{ charge, "forgot charger", 1 },
		{ charge, "broken charger", 2 },
		{ numbers, "forty one", 1 },
		{ numbers, "forty-one", 1 },
		{ numbers, "41", 1 },
		{ numbers, "twenty one", 2 },
		{ numbers, "one hundred", 3 },
		{ numbers, "hundred", 3 },
		{ numbers, "three am", 4 },
		{ numbers, "3 am", 4 },
		{ numbers, "ten out of ten", 5 },
		{ numbers, "10/10", 5 },
		{ numbers, "twenty four seven", 6 },
		{ numbers, "24/7", 6 },
		{ numbers, "six seven", 7 },
		{ numbers, "6 7", 7 },
		{ numbers, "first", 8 },
		{ numbers, "forty", nil },
		{ numbers, "four", nil },
		{ numbers, "two", nil },
		{ numbers, "42", nil },
	} :: { { any } }
do
	table.insert(phrased, c)
end
assert(F.canonical("forty one")[1] == "41", F.canonical("forty one")[1])
assert(F.canonical("ninety nine")[1] == "99")
assert(F.canonical("6-7")[1] == "67" and F.canonical("six-seven")[1] == "67")

for _, c in phrased do
	local got = F.match(c[2], c[1])
	if got ~= c[3] then
		print(`FAIL "{c[2]}": want {c[3]}, got {got}`)
		fails += 1
	end
end

assert(F.distance("abcd", "abdc") == 1, "transposition")
assert(F.normalize("  The Apples & Pears!! ") == "apple and pear", F.normalize("  The Apples & Pears!! "))
assert(F.normalize("Éspaña") == "espana")
assert(F.normalize("TÜRKİYE") == "turkiye")
assert(F.normalize("Valparaíso") == "valparaiso")
assert(fails == 0, `{fails} matcher cases failed`)
print(`FuzzyMatcher: all {#cases + #phrased} cases pass`)
