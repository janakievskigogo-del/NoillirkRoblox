--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local RunSettings = require(Shared.RunSettings)
local Topics = require(Shared.Topics)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

local Setup = {}

function Setup.open(
	parent: Instance,
	initial: RunSettings.Settings,
	best: number,
	close: () -> (),
	play: (RunSettings.Settings) -> ()
): Frame
	local settings = table.clone(initial)
	if settings.length == 0 then
		settings.length = 7 -- solo setup is Classic only; Ranked is a 1v1 in PLAY MULTIPLAYER
	end
	local modal, body = Screen.modal(parent, "SOLO CLIMB", nil, Vector2.new(570, 560))
	Screen.seat(modal, Vector2.new(570, 560))
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, if Screen.skin then -60 else -52))
	Screen.stack(scroll, 4, 8)
	local edges = scroll:FindFirstChildOfClass("UIPadding")
	if edges then
		edges.PaddingRight = UDim.new(0, 12) -- the scroll bar has its own lane beside the buttons
	end

	local function choices<T>(
		label: string,
		options: { { key: T, text: string } },
		selected: T,
		choose: (T) -> (),
		perRow: number
	)
		Screen.label(
			scroll,
			label,
			{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.MutedOnDark }
		)
		local buttons: { [T]: TextButton } = {}
		local function paint(key: T)
			for value, button in buttons do
				Screen.buttonColors(
					button,
					if value == key then Theme.LobbyCyan else Theme.SlateRaised,
					if value == key then Theme.Ink else Theme.InkOnDark
				)
			end
		end
		for i = 1, #options, perRow do
			local row = Screen.row(scroll, 44)
			local children: { GuiObject } = {}
			for j = i, math.min(i + perRow - 1, #options) do
				local option = options[j]
				local button = Screen.button(row, option.text, function()
					paint(option.key)
					choose(option.key)
				end)
				buttons[option.key] = button
				table.insert(children, button)
			end
			if #children == 5 then
				local function layout()
					if row.AbsoluteSize.X >= 236 then
						row.Size = UDim2.new(1, 0, 0, 44)
						Screen.columns(row, children, 4)
						return
					end
					row.Size = UDim2.new(1, 0, 0, 92)
					for index, child in children do
						local column = (index - 1) % 3
						child.Size = UDim2.new(1 / 3, -3, 0, 44)
						child.Position = UDim2.new(column / 3, column, 0, (index - 1) // 3 * 48)
					end
				end
				row:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
				layout()
			else
				Screen.columns(row, children, 8)
			end
		end
		paint(selected)
	end

	local lengths = {}
	for _, length in RunSettings.Lengths do
		if length > 0 then
			table.insert(lengths, { key = length, text = tostring(length) })
		end
	end
	local function description(): string
		return if settings.length == 0
			then "Ranked climb with 3 balloons. Running out of time pops a balloon!"
			else `{settings.length} prompts, no balloons lost. Running out of time scores 0.`
	end
	local rules: TextLabel
	choices("LENGTH", lengths, settings.length, function(value)
		settings.length = value
		rules.Text = description()
	end, 4)
	rules = Screen.label(scroll, description(), {
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 48),
		MaxTextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	choices(
		"SCORING",
		{ { key = "Crowd", text = "CROWD" }, { key = "Rare", text = "RARE" } },
		settings.scoring,
		function(value)
			settings.scoring = if value == "Rare" then "Rare" else "Crowd"
		end,
		2
	)
	Screen.label(
		scroll,
		`YOUR BEST: {Screen.format(best)} m`,
		{ Font = Theme.Mono, TextColor3 = Theme.Gold, TextXAlignment = Enum.TextXAlignment.Left }
	)

	local options = { { key = "All", text = Topics.Labels.All } }
	for _, category in Topics.Categories do
		table.insert(options, { key = category, text = Topics.Labels[category] })
	end
	choices("TOPIC", options, settings.topic, function(value)
		settings.topic = value
	end, 2)

	local footer = Screen.row(body, 44)
	footer.Position = UDim2.new(0, 0, 1, -44)
	local cancel = Screen.button(footer, "CANCEL", close, { Cue = "ui_back_close" })
	local start = Screen.button(footer, "START CLIMB", function()
		play(settings)
	end, { Cue = "ui_primary_btn" })
	Screen.buttonColors(start, Theme.LobbyCoral, Color3.new(1, 1, 1))
	Screen.columns(footer, { cancel, start }, 10)
	return modal
end

return Setup
