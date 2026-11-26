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
	close: () -> (),
	play: (RunSettings.Settings) -> ()
): Frame
	local settings = table.clone(initial)
	local modal, body = Screen.modal(parent, "Solo setup", close)
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, -54))
	Screen.stack(scroll, 4, 8)

	local function choices(
		label: string,
		options: { { any } },
		selected: any,
		choose: (any) -> (),
		perRow: number
	)
		Screen.label(
			scroll,
			label,
			{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.MutedOnDark }
		)
		local buttons: { [any]: TextButton } = {}
		for i = 1, #options, perRow do
			local row = Screen.row(scroll, 44)
			local children: { GuiObject } = {}
			for j = i, math.min(i + perRow - 1, #options) do
				local key, text = options[j][1], options[j][2]
				local button = Screen.button(row, text, function()
					for value, control in buttons do
						Screen.buttonColors(
							control,
							if value == key then Theme.Gold else Theme.PanelDeep,
							if value == key then Theme.Ink else Theme.InkOnDark
						)
					end
					choose(key)
				end)
				if key == selected then
					Screen.accent(button, Theme.Gold)
				end
				buttons[key] = button
				table.insert(children, button)
			end
			Screen.columns(row, children)
		end
	end

	choices("Scoring", { { "Crowd", "Crowd" }, { "Rare", "Rare" } }, settings.scoring, function(value)
		settings.scoring = value
	end, 2)
	choices("Length", { { 10, "10" }, { 20, "20" }, { 0, "∞" } }, settings.length, function(value)
		settings.length = value
	end, 3)
	choices(
		"Format",
		{ { "SkyClimb", "Sky Climb · 3 Balloons" }, { "Unlimited", "Unlimited · No Balloon Loss" } },
		settings.format,
		function(value)
			settings.format = value
		end,
		1
	)

	local options: { { any } } = { { "All", Topics.Labels.All } }
	for _, category in Topics.Categories do
		table.insert(options, { category, Topics.Labels[category] })
	end
	choices("Topic", options, settings.topic, function(value)
		settings.topic = value
	end, 2)

	Screen.accent(
		Screen.button(body, "Play", function()
			play(settings)
		end, { Position = UDim2.new(0, 0, 1, -44) }),
		Theme.Gold
	)
	return modal
end

return Setup
