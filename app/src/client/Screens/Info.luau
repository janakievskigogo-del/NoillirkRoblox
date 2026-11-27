--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Scoring = require(Shared.Scoring)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Toolbar = require(script.Parent.Toolbar)

local Info = {}
local tierArt: { { pixels: { string }, color: Color3 } } = {
	{ pixels = { "..###", ".....", "#####", ".....", ".###." }, color = Theme.Mint },
	{ pixels = { "..##.", ".###.", "#####", "#####", ".###." }, color = Color3.fromHex("#A7CEE8") },
	{ pixels = { "..#..", ".#.#.", "#...#", ".#.#.", "..#.." }, color = Color3.fromHex("#78A9FF") },
	{ pixels = { "#...#", ".#.#.", ".###.", "..#..", "..#.." }, color = Color3.fromHex("#BCA9FF") },
	{ pixels = { "..##.", ".##..", ".##..", ".###.", "..###" }, color = Color3.fromHex("#F2E4CC") },
	{ pixels = { "#.#.#", ".###.", "#####", ".###.", "#.#.#" }, color = Theme.Gold },
}

function Info.open(parent: Instance, close: () -> ()): Frame
	local modal, body = Screen.modal(parent, "HOW TO PLAY", nil)
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, -52))
	Screen.stack(scroll, 4, 6)
	for i, rule in
		{
			"Answer the prompt. Submit one answer at a time.",
			"Wrong? Try again. Your guess bounces back and you can keep guessing until time runs out.",
			"In Rare, rarer answers lift you higher. In Crowd, the most popular answers lift you higher. Each point earns 10 m of lift.",
			"Play Solo for 7, 10, 15 or 20 prompts, or try Endless with 3 balloons. Party is a 7-prompt free-for-all.",
		}
	do
		local row = Screen.row(scroll, 50)
		Screen.label(
			row,
			tostring(i),
			{ Size = UDim2.fromOffset(26, 44), Font = Theme.Mono, TextColor3 = Theme.Gold }
		)
		Screen.label(row, rule, {
			Position = UDim2.fromOffset(31, 0),
			Size = UDim2.new(1, -37, 1, 0),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 16,
		})
	end
	Screen.label(scroll, "ALTITUDE TIERS", { Font = Theme.Title, TextColor3 = Theme.Gold })
	for i, tier in Scoring.Tiers do
		local row = Screen.panel(
			scroll,
			{ Size = UDim2.new(1, -4, 0, 34), BackgroundColor3 = Theme.SlateRaised },
			Theme.PromptEdge
		)
		local art = tierArt[i]
		Toolbar.pixel(row, art.pixels, art.color, UDim2.new(0, 16, 0.5, 0), 2)
		Screen.label(row, tier.name, {
			Position = UDim2.fromOffset(30, 0),
			Size = UDim2.new(0.52, -30, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 16,
		})
		Screen.label(row, `{tier.points} pts`, {
			Position = UDim2.fromScale(0.52, 0),
			Size = UDim2.fromScale(0.19, 1),
			Font = Theme.Mono,
			MaxTextSize = 14,
		})
		Screen.label(row, `{Screen.format(tier.meters)} m`, {
			Position = UDim2.fromScale(0.71, 0),
			Size = UDim2.fromScale(0.27, 1),
			Font = Theme.Mono,
			MaxTextSize = 14,
		})
	end
	Screen.accent(Screen.button(body, "GOT IT", close, { Position = UDim2.new(0, 0, 1, -44) }), Theme.Gold)
	return modal
end

return Info
