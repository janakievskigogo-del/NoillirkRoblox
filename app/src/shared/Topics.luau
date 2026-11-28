--!strict

local Topics = {
	Categories = {
		"GenZAndTikTokMemes",
		"BrainrotAndViralInternet",
		"Roblox",
		"GamingAndMinecraft",
		"FunnyAndImaginative",
		"SchoolAndEverydayLife",
		"FoodAndSnacks",
		"AnimalsAndNature",
		"MoviesCartoonsAndAnime",
		"Superheroes",
		"SportsAndFootball",
		"MusicAndPopCulture",
	},
	Labels = {
		All = "All Topics",
		GenZAndTikTokMemes = "Gen-Z & TikTok",
		BrainrotAndViralInternet = "Brainrot & Viral",
		Roblox = "Roblox",
		GamingAndMinecraft = "Gaming & Minecraft",
		FunnyAndImaginative = "Funny & Imaginative",
		SchoolAndEverydayLife = "School & Life",
		FoodAndSnacks = "Food & Snacks",
		AnimalsAndNature = "Animals & Nature",
		MoviesCartoonsAndAnime = "Movies & Anime",
		Superheroes = "Superheroes",
		SportsAndFootball = "Sports & Football",
		MusicAndPopCulture = "Music & Pop Culture",
	} :: { [string]: string },
}

function Topics.featured(): string
	return Topics.Categories[math.floor(os.time() / 86400) % #Topics.Categories + 1]
end

return Topics
