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
