--!strict
-- lune run tests/Prompts.spec

local FuzzyMatcher = require("../src/shared/FuzzyMatcher")
local Topics = require("../src/shared/Topics")
local total, bad, legacyTotal = 0, 0, 0
local seen = {}
local original: { [string]: boolean } =
	{ Classic = true, RobloxGaming = true, GenZ = true, Minecraft = true, Sports = true }

for _, category in Topics.Categories do
	local rows = require(`../src/shared/Prompts/{category}`) :: { { string } }
	assert(#rows >= (if original[category] then 36 else 12), `{category} has only {#rows} prompts`)
	for _, row in rows do
		total += 1
		if original[category] then
			legacyTotal += 1
		end
		assert(not seen[row[1]], "duplicate prompt: " .. row[1])
		seen[row[1]] = true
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
			if not original[category] then
				assert(answer.aliases and #answer.aliases > 0, `missing alias for {answer.text} in {row[1]}`)
				for _, alias in answer.aliases do
					table.insert(guesses, alias)
				end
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
print(`prompts: {total}, problems: {bad}`)
assert(total >= 270 and legacyTotal >= 185 and bad == 0, "prompt bank check failed")
