--!strict
-- Non-repeating prompt picker with cross-run memory (a shuffle bag that remembers between runs).
-- Each draw prefers prompts nobody at the table has ever played: `recall` reports, per prompt id, how
-- many plays ago anyone in the room last saw it (from their saved profiles), and the deck's own `seen`
-- covers the current cycle. So a prompt never repeats until its topic (or, for "All", the whole bank)
-- has been played through, across runs, rooms and sessions. Once a group has played everything in a
-- topic, it replays the least recently played quarter first. Two rounds in a row never share a
-- sub-theme (the same #1 answer). Pure Luau for Lune tests.

export type Bank = {
	Categories: { string },
	ByCategory: { [string]: { any } },
	Weights: { [string]: number }?,
}
-- Prompt id -> plays ago (0 = the last prompt played). Missing ids were never played (or were forgotten).
export type Ages = { [number]: number }
export type Deck = {
	bank: Bank,
	seen: { [number]: boolean },
	lastTopic: string?,
	lastTheme: string?,
	lastId: number?,
	roll: () -> number,
	recall: (() -> Ages)?,
	draw: (Deck, topic: string) -> any,
}

local PromptDeck = {
	-- Saved history length per player: more than the whole bank, so recency covers every prompt.
	HISTORY = 400,
}

local EMPTY: Ages = {}

local function theme(prompt: any): string
	return (string.lower(prompt.answers[1].text):gsub("[^%w]", ""))
end

-- Note that `id` was just played: it moves to the newest end of the history.
function PromptDeck.record(history: { number }, id: number)
	local index = table.find(history, id)
	if index then
		table.remove(history, index)
	end
	table.insert(history, id)
	while #history > PromptDeck.HISTORY do
		table.remove(history, 1)
	end
end

-- Clean a saved history: whole positive ids, no duplicates (the later play wins), newest last, at most
-- HISTORY entries.
function PromptDeck.sanitize(raw: any): { number }
	local list: { number } = {}
	if type(raw) == "table" then
		for _, id in raw do
			if type(id) == "number" and id == math.floor(id) and id > 0 and id < 1e7 then
				PromptDeck.record(list, id)
			end
		end
	end
	return list
end

-- Merge several players' histories: each prompt's age is its most recent play by anyone.
function PromptDeck.ages(histories: { { number } }): Ages
	local ages: Ages = {}
	for _, history in histories do
		local count = #history
		for index, id in history do
			local age = count - index
			local current = ages[id]
			if current == nil or age < current then
				ages[id] = age
			end
		end
	end
	return ages
end

-- Prompts of `topic` this deck has not used in its current cycle, split into never played by the table
-- (fresh) and played before (stale).
local function split(deck: Deck, topic: string, ages: Ages): ({ any }, { any })
	local fresh, stale = {}, {}
	for _, prompt in deck.bank.ByCategory[topic] do
		if not deck.seen[prompt.id] then
			if ages[prompt.id] == nil then
				table.insert(fresh, prompt)
			else
				table.insert(stale, prompt)
			end
		end
	end
	return fresh, stale
end

-- Weighted topic for "All": topics with never-played prompts first, never the same topic twice in a row
-- when another one is available.
local function pickTopic(deck: Deck, ages: Ages): string
	local options: { { any } } = {}
	local total = 0
	local function gather(needFresh: boolean, allowRepeat: boolean)
		for _, topic in deck.bank.Categories do
			if allowRepeat or topic ~= deck.lastTopic then
				local fresh, stale = split(deck, topic, ages)
				if #fresh > 0 or (not needFresh and #stale > 0) then
					local weight = (deck.bank.Weights and deck.bank.Weights[topic]) or 1
					total += weight
					table.insert(options, { topic, weight })
				end
			end
		end
	end
	gather(true, false)
	if #options == 0 then
		gather(true, true)
	end
	if #options == 0 then
		gather(false, false)
	end
	if #options == 0 then
		gather(false, true)
	end
	if #options == 0 then
		-- This deck has used the whole bank: start a fresh cycle everywhere.
		table.clear(deck.seen)
		gather(false, false)
		if #options == 0 then
			gather(false, true)
		end
	end
	local roll = deck.roll() * total
	for _, option in options do
		roll -= option[2]
		if roll < 0 then
			return option[1]
		end
	end
	return options[#options][1]
end

local function draw(deck: Deck, topic: string): any
	local ages = if deck.recall then deck.recall() else EMPTY
	if topic == "All" or not deck.bank.ByCategory[topic] then
		topic = pickTopic(deck, ages)
	end
	deck.lastTopic = topic
	local fresh, stale = split(deck, topic, ages)
	if #fresh == 0 and #stale == 0 then
		-- This deck has used every prompt in the topic: begin its next cycle.
		for _, prompt in deck.bank.ByCategory[topic] do
			deck.seen[prompt.id] = nil
		end
		fresh, stale = split(deck, topic, ages)
	end
	local pool = fresh
	if #pool == 0 then
		-- The table has played everything here before: replay the least recently played quarter.
		table.sort(stale, function(a, b)
			local x, y = ages[a.id], ages[b.id]
			return if x == y then a.id < b.id else x > y
		end)
		pool = table.move(stale, 1, math.max(1, math.ceil(#stale / 4)), 1, {})
	end
	local candidates = {}
	for _, prompt in pool do
		if theme(prompt) ~= deck.lastTheme and prompt.id ~= deck.lastId then
			table.insert(candidates, prompt)
		end
	end
	if #candidates == 0 then
		candidates = pool
	end
	local pick = candidates[math.floor(deck.roll() * #candidates) + 1]
	deck.seen[pick.id] = true
	deck.lastTheme, deck.lastId = theme(pick), pick.id
	return pick
end

-- `roll` returns a number in [0, 1) and defaults to math.random. `recall` returns the merged play
-- history of everyone the deck deals to (see PromptDeck.ages); without it the deck only remembers itself.
function PromptDeck.new(bank: Bank, roll: (() -> number)?, recall: (() -> Ages)?): Deck
	return {
		bank = bank,
		seen = {},
		lastTopic = nil,
		lastTheme = nil,
		lastId = nil,
		roll = roll or function()
			return math.random()
		end,
		recall = recall,
		draw = draw,
	}
end

return PromptDeck
