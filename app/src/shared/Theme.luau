--!strict
-- Noillirk "Ember Dusk" palette: the only place UI colours and fonts are defined.

local Theme = {
	Ink = Color3.fromHex("#231F20"),
	Card = Color3.fromHex("#FFFDF7"),
	Panel = Color3.fromHex("#1A1D26"),
	PanelDeep = Color3.fromHex("#13151C"),
	PanelEdge = Color3.fromHex("#C9C2AE"),
	Slate = Color3.fromHex("#14181E"),
	SlateRaised = Color3.fromHex("#1D222B"),
	PromptFill = Color3.fromHex("#171B24"),
	PromptEdge = Color3.fromHex("#7F8A99"),
	InkOnDark = Color3.fromHex("#F3EEDF"),
	MutedOnDark = Color3.fromHex("#9A9484"),
	Mint = Color3.fromHex("#62D6A8"),
	Muted = Color3.fromHex("#6B6253"),
	Gold = Color3.fromHex("#F4C542"),
	Orange = Color3.fromHex("#E87722"),
	GoldEdge = Color3.fromHex("#B7791F"),
	Coral = Color3.fromHex("#F07A5A"),
	Danger = Color3.fromHex("#E0574F"),
	Success = Color3.fromHex("#4FA36C"),
	SkyLow = Color3.fromHex("#F7C59F"),
	SkyMid = Color3.fromHex("#B9A7E0"),
	SkyHigh = Color3.fromHex("#2E2A4F"),
	HillLight = Color3.fromHex("#5E8C61"),
	HillDark = Color3.fromHex("#3F6B4A"),
	Cloud = Color3.fromHex("#FFF6EA"),
	-- Lobby palette: navy panels, coral primary action, cyan secondary accent.
	LobbyNavy = Color3.fromHex("#141E30"),
	LobbyCoral = Color3.fromHex("#FF4D8D"),
	LobbyCyan = Color3.fromHex("#5CE1E6"),

	Title = Enum.Font.Arcade,
	Body = Enum.Font.BuilderSans,
	BodyBold = Enum.Font.BuilderSansBold,
	Mono = Enum.Font.RobotoMono,

	Corner = 6,
	Stroke = 3,
	Shadow = 4,
	MinTouch = 44,

	-- Card themes: fill / panel / ink per theme id.
	CardThemes = {
		Parchment = {
			card = Color3.fromHex("#FFFDF7"),
			panel = Color3.fromHex("#F6F1E3"),
			ink = Color3.fromHex("#231F20"),
		},
		["Night Sky"] = {
			card = Color3.fromHex("#2B2747"),
			panel = Color3.fromHex("#1E1B33"),
			ink = Color3.fromHex("#F6F1E3"),
		},
		Meadow = {
			card = Color3.fromHex("#F1F8EC"),
			panel = Color3.fromHex("#DCEBD3"),
			ink = Color3.fromHex("#1F3324"),
		},
		Candy = {
			card = Color3.fromHex("#FFF2F7"),
			panel = Color3.fromHex("#FBDDEA"),
			ink = Color3.fromHex("#3A1F2C"),
		},
	} :: { [string]: { card: Color3, panel: Color3, ink: Color3 } },
}

return Theme
