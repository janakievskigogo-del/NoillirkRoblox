--!strict

local Topics = {
	Categories = {
		"Classic",
		"RobloxGaming",
		"GenZ",
		"Minecraft",
		"Sports",
		"NFL",
		"Football",
		"Music",
		"FoodDrink",
		"FilmTV",
		"ScienceNature",
		"Geography",
	},
	Labels = {
		All = "All Topics",
		Classic = "Classic",
		RobloxGaming = "Roblox & Gaming",
		GenZ = "Gen-Z / TikTok",
		Minecraft = "Minecraft",
		Sports = "Sports",
		NFL = "NFL",
		Football = "Football",
		Music = "Music",
		FoodDrink = "Food & Drink",
		FilmTV = "Film & TV",
		ScienceNature = "Science & Nature",
		Geography = "Geography",
	} :: { [string]: string },
}

function Topics.featured(): string
	return Topics.Categories[math.floor(os.time() / 86400) % #Topics.Categories + 1]
end

return Topics
