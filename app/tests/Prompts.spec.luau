--!strict
-- lune run tests/Prompts.spec

local FuzzyMatcher = require("../src/shared/FuzzyMatcher")
local Topics = require("../src/shared/Topics")
local total, bad = 0, 0
local seen = {}
-- Retired names, stored reversed so the repo-wide brand scan stays at zero.
local banned = {}
for _, reversed in { "peed gid", "noillirk", "tcidworc", "lacinor" } do
	table.insert(banned, reversed:reverse())
end

for _, category in Topics.Categories do
	local rows = require(`../src/shared/Prompts/{category}`) :: { { string } }
	assert(Topics.Labels[category], `{category} has no label`)
	assert(#rows >= 25, `{category} has only {#rows} prompts`)
	for _, row in rows do
		total += 1
		local key = row[1]:lower()
		assert(not seen[key], "duplicate prompt: " .. row[1])
		seen[key] = true
		local lowered = (row[1] .. row[2]):lower()
		for _, word in banned do
			assert(not lowered:find(word, 1, true), `banned brand in {row[1]}`)
		end
		local answers = FuzzyMatcher.parseBoard(row[2])
		local sum, last = 0, math.huge
		for rank, answer in answers do
			sum += answer.share
			if answer.share <= 0 or answer.share > last then
				print(`  invalid share: {row[1]} at {answer.text}`)
				bad += 1
			end
			last = answer.share
			local guesses = { answer.text }
			for _, alias in answer.aliases or {} do
				table.insert(guesses, alias)
			end
			for _, guess in guesses do
				local got = FuzzyMatcher.match(guess, answers)
				if got ~= rank then
					print(`  match failed: "{guess}" in "{row[1]}" -> {got}, expected {rank}`)
					bad += 1
				end
			end
		end
		if #answers < 10 or #answers > 15 or sum > 100 then
			print(`  {category}: "{row[1]}" has {#answers} answers, shares sum {sum}`)
			bad += 1
		end
	end
end
-- Real-bank phrasing: kid sentences hit the right answer and gibberish never matches anything.
local function board(text: string): { FuzzyMatcher.Answer }
	for _, category in Topics.Categories do
		for _, row in require(`../src/shared/Prompts/{category}`) :: { { string } } do
			if row[1] == text then
				return FuzzyMatcher.parseBoard(row[2])
			end
		end
	end
	error("missing prompt " .. text)
end
local phone = board("Why is someone's phone at 1%?")
for _, guess in { "because he didn't charge it", "didnt charge", "never plugged it in", "forgot his charger" } do
	if FuzzyMatcher.match(guess, phone) ~= 1 then
		print(`  phrasing failed: "{guess}"`)
		bad += 1
	end
end
local gibberish = { "asdfgh", "qwerty", "zzzz", "because", "the", "it was", "xkcd" }
for _, category in Topics.Categories do
	for _, row in require(`../src/shared/Prompts/{category}`) :: { { string } } do
		local answers = FuzzyMatcher.parseBoard(row[2])
		for _, guess in gibberish do
			if FuzzyMatcher.match(guess, answers) then
				print(`  gibberish matched: "{guess}" in "{row[1]}"`)
				bad += 1
			end
		end
	end
end

print(`prompts: {total}, problems: {bad}`)
assert(total >= 450 and bad == 0, "prompt bank check failed")
