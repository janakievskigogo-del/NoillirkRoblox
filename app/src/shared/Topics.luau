--!strict

local Topics = {
	Categories = {
		"Classic",
		"Roblox",
		"Gaming",
		"Minecraft",
		"GenZ",
		"Animals",
		"FoodDrink",
		"School",
		"MoviesCartoons",
		"Football",
		"NFL",
		"Music",
		"Sports",
		"Superheroes",
		"ScienceNature",
		"Geography",
	},
	Labels = {
		All = "All Topics",
		Classic = "Classic",
		Roblox = "Roblox",
		Gaming = "Gaming",
		Minecraft = "Minecraft",
		GenZ = "Gen-Z / TikTok",
		Animals = "Animals",
		FoodDrink = "Food & Drink",
		School = "School & Life",
		MoviesCartoons = "Movies & Cartoons",
		Football = "Football",
		NFL = "NFL",
		Music = "Music",
		Sports = "Sports",
		Superheroes = "Superheroes",
		ScienceNature = "Science & Nature",
		Geography = "Geography",
	} :: { [string]: string },
}

function Topics.featured(): string
	return Topics.Categories[math.floor(os.time() / 86400) % #Topics.Categories + 1]
end

return Topics
