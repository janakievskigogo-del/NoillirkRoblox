--!strict
-- Noillirk: every tunable number lives here.

local Config = {
	GameName = "Noillirk",

	GatherSeconds = 10,
	RoundSeconds = 18,
	RevealSeconds = 6,

	SkyClimbRounds = 7,
	MaxAltitude = 20000,
	LimitedDropEndsUtc = 1796947200, -- December 11, 2026 at 00:00 UTC

	MaxAnswerLength = 40,
	SubmitDebounce = 0.4,

	StartBalloons = 3,

	-- Rate limit for every client -> server call: a bucket of 5, refilled over 3 s.
	RateBurst = 5,
	RateWindow = 3,

	CoinsPerTenPoints = 1,
	RunFinishCoins = 10,
	StreakCoins = 20, -- times the streak day, capped at StreakCap
	StreakCap = 7,

	DataStoreName = "Noillirk_PlayerData_v1",
	DataKeyPrefix = "Noillirk_",
	AutosaveSeconds = 120,
	-- Studio blocks DataStores unless "Enable Studio Access to API Services" is on; set true after enabling it.
	StudioSaves = false,
	-- With an ID of 0, Studio playtests grant the item free so the flow can be tested; set false to turn that off.
	StudioFreePurchases = true,

	-- shortcut: IDs are 0 until the products exist on the Creator Hub; with 0, Studio grants a free test
	-- activation and live servers say the item is not on sale yet.
	GamePasses = {
		ExtraBalloon = 0,
		DoubleCoins = 0,
		TungTungSahur = 0,
	} :: { [string]: number },
	Products = {
		ReInflateRevive = 0,
		HintPeek = 0,
		SkipPrompt = 0,
		TungTungSahurMascot = 0,
	} :: { [string]: number },

	Skins = {
		{ id = "Sunrise", price = 0, color = Color3.fromRGB(242, 120, 90) },
		{ id = "Mint", price = 150, color = Color3.fromRGB(120, 214, 170) },
		{ id = "Grape", price = 250, color = Color3.fromRGB(150, 110, 210) },
		{ id = "Ember", price = 400, color = Color3.fromRGB(230, 80, 50) },
		{ id = "Polka", price = 600, color = Color3.fromRGB(245, 160, 200) },
		{ id = "Starlight", price = 1000, color = Color3.fromRGB(250, 220, 110) },
	},
	Mascots = {
		{ id = "Capybara", name = "Capybara", price = 0, color = Color3.fromHex("#B88560"), vip = false },
		{ id = "SkyFrog", name = "Sky Frog", price = 200, color = Color3.fromHex("#81BC65"), vip = false },
		{ id = "Monarch", name = "Monarch", price = 350, color = Color3.fromHex("#EA843E"), vip = false },
		{
			id = "JellyPuff",
			name = "Jelly Puff",
			price = 500,
			color = Color3.fromHex("#EAA8CB"),
			vip = false,
		},
		{ id = "Axolotl", name = "Axolotl", price = 650, color = Color3.fromHex("#F2B8C6"), vip = false },
		{
			id = "CloudShiba",
			name = "Cloud Shiba",
			price = 800,
			color = Color3.fromHex("#D9A476"),
			vip = false,
		},
		{
			id = "TungTungSahur",
			name = "Tung-Tung Sahur",
			price = 0,
			color = Color3.fromHex("#BD8150"),
			vip = true,
		},
	},
	Themes = {
		{ id = "Parchment", price = 0 },
		{ id = "Night Sky", price = 300 },
		{ id = "Meadow", price = 300 },
		{ id = "Candy", price = 500 },
	},
}

return Config
