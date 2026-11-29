--!strict
-- Noillirk survey bank (server-only, lives in ServerStorage): 9 topic packs, 650 boards with 12+
-- ranked answers each. Packs store compact rows; this loader expands them into full records
-- ({ rank, text, pct, aliases }) and indexes them by id, topic and board type.

local Shared = game:GetService("ReplicatedStorage").Shared
local FuzzyMatcher = require(Shared.FuzzyMatcher)
local Topics = require(Shared.Topics)

export type BoardType = "UniversalConsensus" | "CompetitiveSpread"
export type Answer = FuzzyMatcher.Answer & { rank: number, pct: number }
export type Prompt = {
	id: number,
	question: string,
	text: string, -- same as question; kept for the round/reveal code that reads `text`
	category: string, -- topic label, e.g. "TikTok / Gen Z"
	topic: string, -- Topics key used by settings, decks and labels
	boardType: BoardType,
	answers: { Answer },
}

local Prompts = {
	Categories = Topics.Categories,
	Labels = Topics.Labels,
	Weights = Topics.Weights,
	ByCategory = {} :: { [string]: { Prompt } },
	ById = {} :: { [number]: Prompt },
	ByBoardType = { UniversalConsensus = {}, CompetitiveSpread = {} } :: { [BoardType]: { Prompt } },
}

local function splitAliases(list: string): { string }
	local aliases = {}
	for alias in (list .. ","):gmatch("%s*(.-)%s*,") do
		if alias ~= "" then
			table.insert(aliases, alias)
		end
	end
	return aliases
end

for _, topic in Topics.Categories do
	local rows = require(script:FindFirstChild(topic) :: ModuleScript) :: { { any } }
	local list: { Prompt } = {}
	for _, row in rows do
		local answers: { Answer } = {}
		for rank, entry in row[4] do
			answers[rank] = {
				rank = rank,
				text = entry[1],
				pct = entry[2],
				share = entry[2],
				aliases = splitAliases(entry[3]),
			}
		end
		local prompt: Prompt = {
			id = row[1],
			question = row[2],
			text = row[2],
			category = Topics.Labels[topic],
			topic = topic,
			boardType = if row[3] == "U" then "UniversalConsensus" else "CompetitiveSpread",
			answers = answers,
		}
		assert(not Prompts.ById[prompt.id], `duplicate prompt id {prompt.id}`)
		Prompts.ById[prompt.id] = prompt
		table.insert(list, prompt)
		table.insert(Prompts.ByBoardType[prompt.boardType], prompt)
	end
	Prompts.ByCategory[topic] = list
end

function Prompts.get(id: number): Prompt?
	return Prompts.ById[id]
end

return Prompts
