--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Scoring = require(Shared.Scoring)
local Theme = require(Shared.Theme)
local Banner = require(script.Parent.Parent.Banner)
local Screen = require(script.Parent.Parent.Screen)

local Results = {}

function Results.create(parent: Instance, payload: { [string]: any }, home: () -> (), again: (() -> ())?)
	local party = payload.kind == "Party"
	local title = if party then (if payload.won then "PARTY WIN" else "PARTY RESULTS") else "CLIMB COMPLETE"
	local root, body = Screen.modal(parent, title, nil, Vector2.new(570, 580))
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, -100))
	Screen.stack(scroll, 4, 6)

	local metrics = Screen.row(scroll, 62)
	local function metric(label: string, value: string): Frame
		local panel = Screen.panel(metrics, { BackgroundColor3 = Theme.SlateRaised }, Theme.PromptEdge)
		Screen.label(
			panel,
			label,
			{ Position = UDim2.fromOffset(0, 5), MaxTextSize = 14, TextColor3 = Theme.MutedOnDark }
		)
		Screen.label(panel, value, {
			Position = UDim2.fromOffset(0, 28),
			Size = UDim2.new(1, 0, 0, 27),
			MaxTextSize = 24,
			Font = Theme.Mono,
		})
		return panel
	end
	Screen.columns(metrics, {
		metric("FINAL ALTITUDE", Screen.format(payload.altitude) .. " m"),
		metric("SCORE", Screen.format(payload.score) .. " pts"),
		metric("BEST ALTITUDE", Screen.format(payload.bestAltitude) .. " m"),
	})

	local reward = Screen.panel(
		scroll,
		{ Size = UDim2.new(1, -4, 0, 43), BackgroundColor3 = Theme.SlateRaised },
		Theme.GoldEdge
	)
	Screen.label(
		reward,
		`+{Screen.format(payload.feathers)} FEATHERS`,
		{ Size = UDim2.fromScale(1, 1), Font = Theme.Mono, TextColor3 = Theme.Gold }
	)
	Screen.label(scroll, "ALTITUDE TIERS", { Font = Theme.Title, TextColor3 = Theme.Gold })
	for _, tier in Scoring.Tiers do
		local row = Screen.row(scroll, 23)
		Screen.label(
			row,
			tier.name,
			{ Size = UDim2.fromScale(0.68, 1), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16 }
		)
		Screen.label(row, Screen.format(payload.tierCounts[tier.name] or 0), {
			Position = UDim2.fromScale(0.7, 0),
			Size = UDim2.fromScale(0.28, 1),
			Font = Theme.Mono,
			TextXAlignment = Enum.TextXAlignment.Right,
			MaxTextSize = 16,
		})
	end

	if party then
		Screen.label(scroll, "PARTY STANDINGS", { Font = Theme.Title, TextColor3 = Theme.Gold })
		local localUserId = game:GetService("Players").LocalPlayer.UserId
		for _, standing in payload.standings or {} do
			local row = Screen.row(scroll, 44)
			local color = if standing.userId == localUserId then Theme.Gold else Theme.InkOnDark
			Banner.create(row, standing.mascot or "Capybara", `#{standing.rank}  {standing.name}`, {
				Size = UDim2.fromScale(0.54, 1),
			})
			Screen.label(row, Screen.format(standing.score) .. " pts", {
				Position = UDim2.fromScale(0.55, 0),
				Size = UDim2.fromScale(0.20, 1),
				TextXAlignment = Enum.TextXAlignment.Right,
				Font = Theme.Mono,
				TextColor3 = color,
				MaxTextSize = 14,
			})
			Screen.label(row, Screen.format(standing.altitude) .. " m", {
				Position = UDim2.fromScale(0.75, 0),
				Size = UDim2.fromScale(0.23, 1),
				TextXAlignment = Enum.TextXAlignment.Right,
				Font = Theme.Mono,
				TextColor3 = color,
				MaxTextSize = 14,
			})
		end
	end

	if again then
		Screen.accent(
			Screen.button(body, "QUICK REMATCH: PLAY AGAIN", again, { Position = UDim2.new(0, 0, 1, -92) }),
			Theme.Gold
		)
	else
		Screen.label(body, "Daily done. A new one starts at 00:00 UTC.", {
			Position = UDim2.new(0, 0, 1, -92),
			Size = UDim2.new(1, 0, 0, 44),
			TextColor3 = Theme.Gold,
			MaxTextSize = 16,
		})
	end
	Screen.button(body, "BACK TO LOBBY", home, { Position = UDim2.new(0, 0, 1, -44) })
	return root
end

return Results
