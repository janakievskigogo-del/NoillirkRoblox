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
assert(F.distance("abcd", "abdc") == 1, "transposition")
assert(F.normalize("  The Apples & Pears!! ") == "apple and pear", F.normalize("  The Apples & Pears!! "))
assert(F.normalize("Éspaña") == "espana")
assert(F.normalize("TÜRKİYE") == "turkiye")
assert(F.normalize("Valparaíso") == "valparaiso")
assert(fails == 0, `{fails} matcher cases failed`)
print("FuzzyMatcher: all " .. #cases .. " cases pass")
