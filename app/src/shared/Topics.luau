--!strict

local Topics = {
	-- Keys are pack module names (<= 24 chars for saved settings). TikTok / Gen Z is the featured first pill.
	Categories = {
		"TikTokGenZ",
		"BrainrotMemes",
		"Roblox",
		"GamingStreamers",
		"EverydaySchool",
		"FoodSnacks",
		"Animals",
		"MoviesCartoons",
		"Sports",
	},
	Labels = {
		All = "All Topics",
		TikTokGenZ = "TikTok / Gen Z",
		BrainrotMemes = "Brainrot & Viral Memes",
		Roblox = "Roblox",
		GamingStreamers = "Gaming & Streamers",
		EverydaySchool = "Everyday & School",
		FoodSnacks = "Food & Snacks",
		Animals = "Animals",
		MoviesCartoons = "Movies & Cartoons",
		Sports = "Sports",
	} :: { [string]: string },
	-- How often "All Topics" picks each topic (default 1): viral boards come up first and most.
	Weights = { TikTokGenZ = 3, BrainrotMemes = 1.5 } :: { [string]: number },
}

function Topics.featured(): string
	return Topics.Categories[math.floor(os.time() / 86400) % #Topics.Categories + 1]
end

return Topics
