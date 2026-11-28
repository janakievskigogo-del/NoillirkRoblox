--!strict
-- Server-only prompt registry: 12 category packs (children of this module) live in ServerStorage.
-- Each board uses "Answer/alias:share|..." in most-to-least common order.

local Shared = game:GetService("ReplicatedStorage").Shared
local FuzzyMatcher = require(Shared.FuzzyMatcher)
local Topics = require(Shared.Topics)

export type Prompt = { id: string, category: string, text: string, answers: { FuzzyMatcher.Answer } }

local catalog: { [string]: { { string } } } = {
	GenZAndTikTokMemes = require(script.GenZAndTikTokMemes),
	BrainrotAndViralInternet = require(script.BrainrotAndViralInternet),
	Roblox = require(script.Roblox),
	GamingAndMinecraft = require(script.GamingAndMinecraft),
	FunnyAndImaginative = require(script.FunnyAndImaginative),
	SchoolAndEverydayLife = require(script.SchoolAndEverydayLife),
	FoodAndSnacks = require(script.FoodAndSnacks),
	AnimalsAndNature = require(script.AnimalsAndNature),
	MoviesCartoonsAndAnime = require(script.MoviesCartoonsAndAnime),
	Superheroes = require(script.Superheroes),
	SportsAndFootball = require(script.SportsAndFootball),
	MusicAndPopCulture = require(script.MusicAndPopCulture),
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
