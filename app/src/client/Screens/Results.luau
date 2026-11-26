--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

local OUTCOMES = {
	{ key = "top", label = "Top answer", color = Theme.Gold },
	{ key = "board", label = "On the board", color = Theme.Mint },
	{ key = "passed", label = "Passed", color = Theme.PanelEdge },
	{ key = "timeout", label = "Timed out", color = Theme.Danger },
	{ key = "missed", label = "Not listed", color = Color3.fromHex("#A77687") },
}

local Results = {}

function Results.create(
	parent: Instance,
	payload: { [string]: any },
	actions: { home: () -> (), again: () -> (), party: () -> (), topic: () -> () }
)
	local root, body = Screen.modal(
		parent,
		if payload.won then "Party winner" else "Climb results",
		actions.home,
		Vector2.new(690, 495)
	)
	root.Name = "Results"
	local scroll = Screen.scroll(body, UDim2.fromScale(1, 1))
	local left = Screen.frame(scroll)
	local right = Screen.frame(scroll)
	Screen.stack(left, 5, 7)
	Screen.stack(right, 5, 7)

	Screen.label(
		left,
		payload.title,
		{ Font = Theme.Title, MaxTextSize = 25, TextColor3 = Theme.Mint, Size = UDim2.new(1, 0, 0, 32) }
	)
	Screen.label(
		left,
		Screen.format(payload.altitude) .. "m",
		{ Font = Theme.Mono, MaxTextSize = 34, TextColor3 = Theme.Gold, Size = UDim2.new(1, 0, 0, 40) }
	)
	Screen.label(
		left,
		Screen.format(payload.score) .. " pts  ·  +" .. Screen.format(payload.coins) .. " coins",
		{ Font = Theme.Mono, MaxTextSize = 15 }
	)
	local bar = Screen.panel(left, { Size = UDim2.new(1, -6, 0, 12) }, Theme.PanelDeep)
	bar.BackgroundColor3 = Theme.PanelDeep
	local legends = Screen.row(left, 57)
	local total = 0
	for _, item in OUTCOMES do
		total += payload.outcomes[item.key] or 0
	end
	local start = 0
	for i, item in OUTCOMES do
		local amount = payload.outcomes[item.key] or 0
		local span = amount / math.max(1, total)
		if span > 0 then
			Screen.frame(bar, {
				BackgroundTransparency = 0,
				BackgroundColor3 = item.color,
				Position = UDim2.fromScale(start, 0),
				Size = UDim2.fromScale(span, 1),
			})
			start += span
		end
		local col = (i - 1) % 2
		Screen.label(legends, amount .. " " .. item.label, {
			TextColor3 = item.color,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(0.5, -2, 0, 18),
			Position = UDim2.new(col / 2, 2, 0, math.floor((i - 1) / 2) * 19),
			MaxTextSize = 13,
		})
	end
	local again = Screen.button(left, "Play again", actions.again)
	Screen.accent(again, Theme.Gold)
	local row = Screen.row(left, 44)
	Screen.columns(
		row,
		{ Screen.button(row, "Party", actions.party), Screen.button(row, "New topic", actions.topic) }
	)

	Screen.label(right, "My stats", {
		Font = Theme.Title,
		MaxTextSize = 23,
		TextColor3 = Theme.Gold,
		Size = UDim2.new(1, 0, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local stats: { TextLabel } = {}
	for i, name in { "Days played", "Streak", "Best altitude", "Total wins" } do
		local tile = Screen.panel(right, { Size = UDim2.new(1, -4, 0, 38) }, Theme.PanelDeep)
		tile.BackgroundColor3 = Theme.PanelDeep
		Screen.label(tile, name, {
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.new(0.56, -8, 1, 0),
			MaxTextSize = 15,
		})
		stats[i] = Screen.label(tile, "0", {
			Font = Theme.Mono,
			TextColor3 = Theme.Mint,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromScale(0.56, 0),
			Size = UDim2.new(0.44, -8, 1, 0),
			MaxTextSize = 15,
		})
	end

	return {
		root = root,
		update = function(profile: { [string]: any })
			stats[1].Text = Screen.format(profile.daysPlayed or 0)
			stats[2].Text = Screen.format(profile.streak or 0)
			stats[3].Text = Screen.format(profile.bestAltitude or 0) .. "m"
			stats[4].Text = Screen.format(profile.totalWins or 0)
		end,
		layout = function(width: number)
			local narrow = width < 640
			left.Size = if narrow then UDim2.new(1, -5, 0, 310) else UDim2.new(0.56, -9, 0, 310)
			right.Size = if narrow then UDim2.new(1, -5, 0, 244) else UDim2.new(0.44, -7, 0, 244)
			right.Position = if narrow then UDim2.fromOffset(0, 314) else UDim2.fromScale(0.56, 0)
		end,
	}
end

return Results
