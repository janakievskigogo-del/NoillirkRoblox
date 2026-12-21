--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

export type Key = "sfx" | "reduceMotion" | "tradeRequests"
export type Values = { sfx: boolean, reduceMotion: boolean, tradeRequests: boolean }

local rows: { { key: Key, label: string, description: string } } = {
	{ key = "sfx", label = "SOUND EFFECTS", description = "Clicks, countdown, reveals" },
	{ key = "reduceMotion", label = "REDUCE MOTION", description = "No animations or drifting particles" },
	{ key = "tradeRequests", label = "TRADE REQUESTS", description = "Let other players send you trades" },
}

local Settings = {}

function Settings.open(parent: Instance, values: Values, change: (Key, boolean) -> (), close: () -> ())
	local modal, body = Screen.modal(parent, "SETTINGS", nil, Vector2.new(460, 340))
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, -52))
	local list = Screen.stack(scroll, 4, 8)
	local toggles: { [Key]: TextButton } = {}
	for _, entry in rows do
		local row = Screen.panel(
			scroll,
			{ Size = UDim2.new(1, -6, 0, 61), BackgroundColor3 = Theme.SlateRaised },
			Theme.PromptEdge
		)
		Screen.label(row, entry.label, {
			Position = UDim2.fromOffset(9, 4),
			Size = UDim2.new(1, -78, 0, 22),
			MaxTextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local detail = Screen.label(row, entry.description, {
			Position = UDim2.fromOffset(9, 26),
			Size = UDim2.new(1, -78, 0, 30),
			TextColor3 = Theme.InkOnDark,
			TextWrapped = true,
			MaxTextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		toggles[entry.key] = Screen.button(row, "", function()
			change(entry.key, not values[entry.key])
		end, { Position = UDim2.new(1, -62, 0.5, -22), Size = UDim2.fromOffset(54, 44), Name = entry.key })
		local function fitRow()
			local available = scroll.AbsoluteSize.Y - 8
			local gap = math.clamp(math.floor((available - 144) / 2), 5, 8)
			list.Padding = UDim.new(0, gap)
			local h = math.clamp(math.floor((available - gap * 2) / 3), 48, 61)
			row.Size = UDim2.new(1, -6, 0, h)
			detail.Size = UDim2.new(1, -78, 0, h - 28)
		end
		scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRow)
		fitRow()
	end
	local function update()
		for key, button in toggles do
			local enabled = values[key]
			button.Text = if enabled then "ON" else "OFF"
			Screen.buttonColors(
				button,
				if enabled then Theme.Gold else Theme.PanelDeep,
				if enabled then Theme.Ink else Theme.InkOnDark
			)
		end
	end
	update()
	Screen.accent(Screen.button(body, "DONE", close, { Position = UDim2.new(0, 0, 1, -44) }), Theme.Gold)
	return modal, update
end

return Settings
