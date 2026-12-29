--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Scoring = require(Shared.Scoring)
local AltitudeCurve = require(Shared.AltitudeCurve)

-- Largest single-answer lift a tier can give inside a 7-round Classic climb (the curve is steepest
-- around the snow mountains), shown as "up to" on the ladder.
local function classicPeak(points: number): number
	local best = 0
	for from = 0, 700 - points, 5 do
		best = math.max(best, AltitudeCurve.altitude(from + points) - AltitudeCurve.altitude(from))
	end
	return math.floor(best / 10 + 0.5) * 10
end
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Toolbar = require(script.Parent.Toolbar)

local Info = {}
local RANKS: { [string]: string } = {
	["True Noillirk"] = "#1, 60%+",
	["Sky High"] = "#1",
	["Jet Stream"] = "#2-4",
	["Cloud Nine"] = "#5-9",
	Kite = "next third",
	Treetop = "next third",
	Grounded = "last third",
}
local tierArt: { { pixels: { string }, color: Color3 } } = {
	{
		pixels = { "...#.", "..###", "...#.", "#####", ".###." },
		color = Color3.fromHex(Scoring.colorHex("Grounded")),
	},
	{
		pixels = { "..#..", ".###.", "#####", "..#..", "..#.." },
		color = Color3.fromHex(Scoring.colorHex("Treetop")),
	},
	{
		pixels = { "..#..", ".###.", "#####", ".###.", "..#.." },
		color = Color3.fromHex(Scoring.colorHex("Kite")),
	},
	{
		pixels = { "..##.", ".####", "#####", ".###.", "....." },
		color = Color3.fromHex(Scoring.colorHex("Cloud Nine")),
	},
	{
		pixels = { "..#..", "..#..", "#####", "..#..", ".###." },
		color = Color3.fromHex(Scoring.colorHex("Jet Stream")),
	},
	{
		pixels = { "#.#.#", ".###.", "#####", ".###.", "#.#.#" },
		color = Color3.fromHex(Scoring.colorHex("Sky High")),
	},
	{
		pixels = { "..#..", "#.#.#", "#####", "#####", ".###." },
		color = Color3.fromHex(Scoring.colorHex("True Noillirk")),
	},
}

function Info.open(parent: Instance, close: () -> ()): Frame
	local modal, body = Screen.modal(parent, "HOW TO PLAY", nil)
	Screen.seat(modal, Vector2.new(570, 560))
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, if Screen.skin then -60 else -52))
	Screen.stack(scroll, 4, 6)
	for i, rule in
		{
			"Answer the prompt. Submit one answer at a time.",
			"Wrong? Try again. Your guess bounces back and you can keep guessing until time runs out.",
			"Crowd: the most popular answer on the board is Sky High. Rarer answers climb less.",
			"Rare: the ladder flips. The rarest listed answer is Sky High.",
			"Points give more lift as you climb. Seven Sky High answers earn 700 points. True Noillirk earns twice as many points per answer.",
			"Daily: the same 7 prompts for everyone, one attempt per UTC day. Leave and come back to resume.",
			"Classic: 7 prompts (or 10, 15, 20), 25 seconds each, play as often as you like.",
			"Ranked (the board in the lobby): 1v1, 7 prompts. Win RP to climb from Bronze to Ascendant.",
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
			{ Size = UDim2.new(1, -4, 0, 34), BackgroundColor3 = Theme.SlateRaised, Skin = "well" },
			Theme.PromptEdge
		)
		local art = tierArt[i]
		Toolbar.pixel(row, art.pixels, art.color, UDim2.new(0, 20, 0.5, 0), 2)
		local rule = RANKS[tier.name]
		local points = `{tier.points} pts`
		Screen.label(row, tier.name, {
			Position = UDim2.fromOffset(34, 0),
			Size = UDim2.new(0.3, -34, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 15,
		})
		Screen.label(row, rule, {
			Position = UDim2.fromScale(0.3, 0),
			Size = UDim2.fromScale(0.26, 1),
			Font = Theme.Mono,
			MaxTextSize = 12,
		})
		Screen.label(row, points, {
			Position = UDim2.fromScale(0.56, 0),
			Size = UDim2.fromScale(0.2, 1),
			Font = Theme.Mono,
			MaxTextSize = 12,
		})
		Screen.label(row, `up to {Screen.format(classicPeak(tier.points))} m`, {
			Position = UDim2.fromScale(0.76, 0),
			Size = UDim2.new(0.24, -10, 1, 0),
			Font = Theme.Mono,
			MaxTextSize = 12,
		})
	end
	Screen.accent(
		Screen.button(body, "GOT IT", close, {
			Cue = "ui_modal_close",
			Position = UDim2.new(0, 8, 1, -46),
			Size = UDim2.new(1, -16, 0, 44),
		}),
		Theme.Gold
	)
	return modal
end

return Info
