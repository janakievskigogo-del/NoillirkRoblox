--!strict
-- Non-repeating prompt picker (a shuffle bag). Solo players keep one deck for their whole server
-- session, so a new run never replays boards they just saw; each Party room has its own deck.
-- No prompt repeats until every prompt in the topic (or, for "All", the whole bank) has been played,
-- and two rounds in a row never share a sub-theme (the same #1 answer). Pure Luau for Lune tests.

export type Bank = {
	Categories: { string },
	ByCategory: { [string]: { any } },
	Weights: { [string]: number }?,
}
export type Deck = {
	bank: Bank,
	seen: { [number]: boolean },
	lastTopic: string?,
	lastTheme: string?,
	lastId: number?,
	roll: () -> number,
	draw: (Deck, topic: string) -> any,
}

local PromptDeck = {}

local function theme(prompt: any): string
	return (string.lower(prompt.answers[1].text):gsub("[^%w]", ""))
end

local function fresh(deck: Deck, topic: string): { any }
	local list = {}
	for _, prompt in deck.bank.ByCategory[topic] do
		if not deck.seen[prompt.id] then
			table.insert(list, prompt)
		end
	end
	return list
end

-- Weighted topic for "All": only topics that still have unplayed prompts, never the same topic twice
-- in a row when another one is available.
local function pickTopic(deck: Deck): string
	local options: { { any } } = {}
	local total = 0
	local function gather(allowRepeat: boolean)
		for _, topic in deck.bank.Categories do
			if (allowRepeat or topic ~= deck.lastTopic) and #fresh(deck, topic) > 0 then
				local weight = (deck.bank.Weights and deck.bank.Weights[topic]) or 1
				total += weight
				table.insert(options, { topic, weight })
			end
		end
	end
	gather(false)
	if #options == 0 then
		gather(true)
	end
	if #options == 0 then
		-- The whole bank has been played: start a fresh cycle everywhere.
		table.clear(deck.seen)
		gather(false)
		if #options == 0 then
			gather(true)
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
	if topic == "All" or not deck.bank.ByCategory[topic] then
		topic = pickTopic(deck)
	end
	deck.lastTopic = topic
	local pool = fresh(deck, topic)
	if #pool == 0 then
		-- Every prompt in this topic has been played: begin its next cycle.
		for _, prompt in deck.bank.ByCategory[topic] do
			deck.seen[prompt.id] = nil
		end
		pool = fresh(deck, topic)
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

-- `roll` returns a number in [0, 1); defaults to math.random.
function PromptDeck.new(bank: Bank, roll: (() -> number)?): Deck
	return {
		bank = bank,
		seen = {},
		lastTopic = nil,
		lastTheme = nil,
		lastId = nil,
		roll = roll or function()
			return math.random()
		end,
		draw = draw,
	}
end

return PromptDeck
