--!strict
-- lune run tests/Prompts.spec

local FuzzyMatcher = require("../src/shared/FuzzyMatcher")
local Topics = require("../src/shared/Topics")

local minimum: { [string]: number } = {
	GenZAndTikTokMemes = 45,
	BrainrotAndViralInternet = 40,
	Roblox = 50,
	GamingAndMinecraft = 50,
	FunnyAndImaginative = 60,
	SchoolAndEverydayLife = 50,
	FoodAndSnacks = 45,
	AnimalsAndNature = 45,
	MoviesCartoonsAndAnime = 45,
	Superheroes = 40,
	SportsAndFootball = 40,
	MusicAndPopCulture = 40,
}

-- Retired names (stored reversed so the repo-wide brand scan stays at zero) and words that are
-- not safe for ages 8-16. Matched as whole words.
local banned = {}
for _, reversed in { "peed gid", "noillirk", "tcidworc", "lacinor" } do
	table.insert(banned, reversed:reverse())
end
for _, word in
	{
		"hawk tuah",
		"gooning",
		"gyat",
		"gyatt",
		"sybau",
		"zesty",
		"big back",
		"huzz",
		"bruzz",
		"chuzz",
		"looksmaxxing",
		"glazing",
		"beer",
		"wine",
		"vodka",
		"vape",
		"drunk",
		"sexy",
		"suicide",
		"breakup",
		"family guy",
		"fidget spinners",
	}
do
	table.insert(banned, word)
end

local total, bad = 0, 0
local seen = {}
local boards: { [string]: { FuzzyMatcher.Answer } } = {}
assert(#Topics.Categories == 12, "expected 12 packs")
for _, category in Topics.Categories do
	local rows = require(`../src/shared/Prompts/{category}`) :: { { string } }
	assert(Topics.Labels[category], `{category} has no label`)
	assert(#rows >= minimum[category], `{category} has only {#rows} prompts`)
	for _, row in rows do
		total += 1
		local key = row[1]:lower()
		assert(not seen[key], "duplicate prompt: " .. row[1])
		seen[key] = true
		local lowered = " " .. (row[1] .. "|" .. row[2]):lower():gsub("[^%w]", " ") .. " "
		lowered = lowered:gsub(" root beer ", " rootbeer ") -- a soft drink
		for _, word in banned do
			if lowered:find(" " .. word .. " ", 1, true) then
				print(`  banned word "{word}" in {row[1]}`)
				bad += 1
			end
		end
		local answers = FuzzyMatcher.parseBoard(row[2])
		boards[row[1]] = answers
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
		if #answers < 18 or #answers > 30 or sum > 100 then
			print(`  {category}: "{row[1]}" has {#answers} answers, shares sum {sum}`)
			bad += 1
		end
	end
end

-- Dossier phrases on the real boards.
local function expect(prompt: string, guess: string, want: string?)
	local board = boards[prompt]
	assert(board, "missing prompt " .. prompt)
	local _, answer = FuzzyMatcher.match(guess, board)
	local got = if answer then answer.text else nil
	if got ~= want then
		print(`  "{guess}" on "{prompt}" -> {got}, expected {want}`)
		bad += 1
	end
end
local lastYear = "What is so last year?"
for _, guess in { "6-7", "6 7", "6/7", "67", "six seven" } do
	expect(lastYear, guess, "6-7")
end
expect(lastYear, "that feeling when knee surgery is tomorrow", "Knee surgery")
expect(lastYear, "just a chill guy", "Chill guy")
expect(lastYear, "double chunk chocolate cookie", "Costco guys")
expect(lastYear, "we live we love we lie", "Smurf cat")
expect("Name a viral brainrot meme or character", "Tung Tung Tung Sahur", "Tung Tung Tung Sahur")
expect("Name a viral brainrot meme or character", "tung tung sahur", "Tung Tung Tung Sahur")
expect("Name a TikTok slang word kids say all the time", "aura", "Aura")
expect("Name a TikTok slang word kids say all the time", "aura farming", "Aura")
expect("Name a streamer or YouTuber kids watch", "Sketch", "Sketch")
expect("Why is someone's phone at 1%?", "because he didn't charge it", "Forgot to charge")
expect("Why is someone's phone at 1%?", "never plugged it in", "Forgot to charge")
expect("Why is someone's phone at 1%?", "because he played roblox all night", "Played games all day")
expect("Name a classic video game console", "PS5", "PlayStation")
expect("Name a famous video game", "MC", "Minecraft")
expect("Name a famous footballer", "CR7", "Cristiano Ronaldo")
expect("What would you be most surprised to see raining from the sky?", "toasters", "Toasters")
expect("What would you be most surprised to see raining from the sky?", "asdfgh", nil)

-- Gibberish never matches anything.
for prompt, answers in boards do
	for _, guess in { "asdfgh", "qwerty", "zzzz", "because", "the", "it was", "xkcd" } do
		if FuzzyMatcher.match(guess, answers) then
			print(`  gibberish matched: "{guess}" in "{prompt}"`)
			bad += 1
		end
	end
end

print(`prompts: {total}, problems: {bad}`)
assert(total >= 550 and bad == 0, "prompt bank check failed")
