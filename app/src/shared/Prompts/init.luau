--!strict
-- Each board uses "Answer/alias:share|..." in most-to-least common order.

local Shared = game:GetService("ReplicatedStorage").Shared
local FuzzyMatcher = require(Shared.FuzzyMatcher)
local Topics = require(Shared.Topics)

export type Prompt = { id: string, category: string, text: string, answers: { FuzzyMatcher.Answer } }

local catalog: { [string]: { { string } } } = {
	Classic = require(script.Classic),
	Roblox = require(script.Roblox),
	Gaming = require(script.Gaming),
	Minecraft = require(script.Minecraft),
	GenZ = require(script.GenZ),
	Animals = require(script.Animals),
	FoodDrink = require(script.FoodDrink),
	School = require(script.School),
	MoviesCartoons = require(script.MoviesCartoons),
	Football = require(script.Football),
	NFL = require(script.NFL),
	Music = require(script.Music),
	Sports = require(script.Sports),
	Superheroes = require(script.Superheroes),
	ScienceNature = require(script.ScienceNature),
	Geography = require(script.Geography),
}

local Prompts =
	{ Categories = Topics.Categories, Labels = Topics.Labels, ByCategory = {} :: { [string]: { Prompt } } }

for _, category in Prompts.Categories do
	local list: { Prompt } = {}
	for i, row in catalog[category] do
		table.insert(list, {
			id = string.format("%s_%03d", category, i),
			category = category,
			text = row[1],
			answers = FuzzyMatcher.parseBoard(row[2]),
		})
	end
	Prompts.ByCategory[category] = list
end

return Prompts
