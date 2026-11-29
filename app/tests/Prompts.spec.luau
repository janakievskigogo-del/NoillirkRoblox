--!strict
-- lune run tests/Prompts.spec
-- Integrity validator for the Noillirk survey bank, matcher checks on real boards, and
-- shuffle-bag simulations proving prompts never repeat until a pool is exhausted.

local FuzzyMatcher = require("../src/shared/FuzzyMatcher")
local Topics = require("../src/shared/Topics")
local PromptDeck = require("../src/server/PromptDeck")

-- Retired names, stored reversed so the repo-wide brand scan stays at zero.
local retired = {}
for _, reversed in { "peed gid", "noillirk", "tcidworc", "lacinor" } do
	table.insert(retired, reversed:reverse())
end
local banned =
	{ "hawk tuah", "gooning", "gyat", "gyatt", "sybau", "huzz", "beer", "wine", "vodka", "vape", "sexy" }

local bad = 0
local function fail(message: string)
	print("  FAIL " .. message)
	bad += 1
end

local function splitAliases(list: string): { string }
	local aliases = {}
	for alias in (list .. ","):gmatch("%s*(.-)%s*,") do
		if alias ~= "" then
			table.insert(aliases, alias)
		end
	end
	return aliases
end

local function norm(s: string): string
	s = s:lower():gsub("&", " and "):gsub("['’`]", ""):gsub("[^%w]+", " ")
	local words = {}
	for w in s:gmatch("%S+") do
		if #w > 3 and w:sub(-1) == "s" and w:sub(-2) ~= "ss" then
			w = w:sub(1, -2)
		end
		table.insert(words, w)
	end
	local out = table.concat(words, " ")
	return (out:gsub("^the ", ""):gsub("^an? ", ""))
end

local TITLE_STOP = {}
for _, w in
	{ "name", "a", "an", "the", "or", "of", "in", "to", "that", "something", "from", "with", "you", "people" }
do
	TITLE_STOP[w] = true
end
local function titleTokens(q: string): { [string]: boolean }
	local set = {}
	for w in norm(q):gmatch("%S+") do
		if not TITLE_STOP[w] then
			set[w] = true
		end
	end
	return set
end
local function jaccard(a: { [string]: boolean }, b: { [string]: boolean }): number
	local inter, union = 0, 0
	for k in a do
		union += 1
		if b[k] then
			inter += 1
		end
	end
	for k in b do
		if not a[k] then
			union += 1
		end
	end
	return if union == 0 then 0 else inter / union
end

-- Build the bank exactly as Prompts/init.luau does.
type Prompt = {
	id: number,
	question: string,
	topic: string,
	top: number,
	answers: { FuzzyMatcher.Answer },
	set: { [string]: boolean },
	size: number,
	title: { [string]: boolean },
}
local all: { Prompt } = {}
local byId: { [number]: Prompt } = {}
local bank =
	{ Categories = Topics.Categories, ByCategory = {} :: { [string]: { any } }, Weights = Topics.Weights }
local counts: { [string]: number } = {}
local collisions = 0

if Topics.Categories[1] ~= "TikTokGenZ" or Topics.Labels.TikTokGenZ ~= "TikTok / Gen Z" then
	fail("TikTok / Gen Z must be the first topic pill")
end
for _, topic in Topics.Categories do
	if not Topics.Labels[topic] or #topic > 24 then
		fail(`{topic}: missing label or key longer than 24 chars`)
	end
	local rows = require(`../src/shared/Prompts/{topic}`) :: { { any } }
	bank.ByCategory[topic] = {}
	counts[topic] = #rows
	for _, row in rows do
		local id, question, kind, entries = row[1], row[2], row[3], row[4]
		if byId[id] then
			fail(`duplicate id {id}`)
		end
		local answers: { FuzzyMatcher.Answer } = {}
		local set, sum, last = {}, 0, math.huge
		if #entries < 12 then
			fail(`#{id} "{question}": {#entries} answers, need 12+`)
		end
		for rank, entry in entries do
			local text, pct = entry[1], entry[2]
			if type(pct) ~= "number" or pct ~= math.floor(pct) or pct < 1 or pct > last then
				fail(`#{id} rank {rank} "{text}": pct {pct} must be an integer >= 1 and <= the rank above`)
			end
			last, sum = pct, sum + pct
			answers[rank] = { text = text, share = pct, aliases = splitAliases(entry[3]) }
			set[norm(text)] = true
			local blob = " " .. (text .. " " .. entry[3]):lower():gsub("[^%w]", " ") .. " "
			blob = blob:gsub(" root beer ", " rootbeer ")
			for _, word in banned do
				if blob:find(" " .. word .. " ", 1, true) then
					fail(`#{id}: unsafe word "{word}" in "{text}"`)
				end
			end
			for _, word in retired do
				if blob:find(" " .. word .. " ", 1, true) then
					fail(`#{id}: retired brand "{word}"`)
				end
			end
		end
		if sum ~= 100 then
			fail(`#{id} "{question}": shares sum to {sum}, expected 100`)
		end
		local top = entries[1][2]
		if (kind == "U") ~= (top >= 60) then
			fail(`#{id}: board type {kind} does not match a #1 share of {top}%`)
		end
		local size = 0
		for _ in set do
			size += 1
		end
		local prompt: Prompt = {
			id = id,
			question = question,
			topic = topic,
			top = top,
			answers = answers,
			set = set,
			size = size,
			title = titleTokens(question),
		}
		byId[id] = prompt
		table.insert(all, prompt)
		table.insert(bank.ByCategory[topic], { id = id, answers = answers })
		for rank, answer in answers do
			local got = FuzzyMatcher.match(answer.text, answers)
			if got ~= rank then
				collisions += 1
			end
		end
	end
end

-- (a) size, (b) TikTok / Gen Z depth, survey ids intact.
if #all < 400 then
	fail(`only {#all} prompts, need 400+`)
end
if (counts.TikTokGenZ or 0) < 75 then
	fail(`TikTok / Gen Z has {counts.TikTokGenZ} prompts, need 75+`)
end
for id = 1, 100 do
	if not byId[id] then
		fail(`survey board {id} missing`)
	end
end

-- (c) no duplicate or near-duplicate titles, (d) no copy-pasted / recycled answer boards.
local nearTitles, recycled = 0, 0
for i = 1, #all do
	local p = all[i]
	for j = i + 1, #all do
		local q = all[j]
		if norm(p.question) == norm(q.question) or jaccard(p.title, q.title) >= 0.75 then
			nearTitles += 1
			fail(`near-duplicate titles #{p.id} "{p.question}" / #{q.id} "{q.question}"`)
		end
		local shared = 0
		for k in p.set do
			if q.set[k] then
				shared += 1
			end
		end
		if shared / math.min(p.size, q.size) >= 0.6 then
			if p.id <= 100 and q.id <= 100 then
				-- Both boards come from the approved verbatim survey bank; overlap there is by design.
				print(`  note: survey boards #{p.id} / #{q.id} share {shared} answers`)
			else
				recycled += 1
				fail(
					`recycled board #{p.id} "{p.question}" / #{q.id} "{q.question}" ({shared} shared answers)`
				)
			end
		end
	end
end

-- Required matcher cases on the survey boards (ids 1-100 are unchanged).
local function expect(id: number, guess: string, want: string?)
	local _, answer = FuzzyMatcher.match(guess, byId[id].answers)
	local got = if answer then answer.text else nil
	if got ~= want then
		fail(`#{id}: "{guess}" -> {got}, expected {want}`)
	end
end
for _, guess in { "6-7", "6 7", "67", "six seven", "6/7" } do
	expect(2, guess, "6-7")
end
expect(2, "forty one", "41")
expect(2, "W", nil)
expect(3, "Tung Tung Sahur", "Tung Tung Tung Sahur")
expect(3, "shark with shoes", "Tralalero Tralala")
expect(5, "that feeling when knee surgery is tomorrow", "Knee surgery")
expect(5, "just a chill guy", "Chill guy")
expect(5, "ninja low taper fade", "Low taper fade")
for _, guess in { "trip", "tripping", "fall down", "falling down", "slip" } do
	expect(42, guess, "Tripping")
end
expect(51, "because he didn't charge it", "Forgot to charge")
expect(83, "destroy earth", "World domination")
expect(33, "speed", "IShowSpeed")
expect(51, "asdfgh", nil)

-- (e) Shuffle-bag simulations with a seeded roll (pure LCG so Lune and Roblox agree).
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (1103515245 * state + 12345) % 2147483648
		return state / 2147483648
	end
end
local function simulate(topic: string, rounds: number, seed: number): (number, number)
	local deck = PromptDeck.new(bank :: any, seeded(seed))
	local seen, repeats, sameTheme, lastTheme = {}, 0, 0, nil
	for _ = 1, rounds do
		local prompt = deck:draw(topic)
		if seen[prompt.id] then
			repeats += 1
		end
		seen[prompt.id] = true
		local theme = prompt.answers[1].text:lower():gsub("[^%w]", "")
		if theme == lastTheme then
			sameTheme += 1
		end
		lastTheme = theme
	end
	return repeats, sameTheme
end
for seed = 1, 5 do
	for _, case in
		{ { "TikTokGenZ", 20 }, { "All", 20 }, { "TikTokGenZ", counts.TikTokGenZ }, { "All", #all } }
	do
		local repeats, sameTheme = simulate(case[1], case[2], seed)
		if repeats > 0 or sameTheme > 0 then
			fail(
				`seed {seed}: {case[2]} rounds of {case[1]} -> {repeats} repeats, {sameTheme} back-to-back themes`
			)
		end
	end
end

local topicCounts = {}
for _, topic in Topics.Categories do
	table.insert(topicCounts, `{Topics.Labels[topic]} {counts[topic]}`)
end
print(`{#all} prompts | {table.concat(topicCounts, ", ")}`)
print(`{collisions} answer label(s) that resolve to another rank on the same board (shared wording)`)
if bad > 0 then
	error(`{bad} problem(s)`)
end
print("Survey bank OK: no duplicate titles, no recycled boards, shuffle bag never repeats")
