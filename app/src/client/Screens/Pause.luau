--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

local Pause = {}

function Pause.open(
	parent: Instance,
	resume: () -> (),
	help: () -> (),
	settings: () -> (),
	leave: () -> (),
	pass: (() -> ())?,
	report: (() -> ())?
): Frame
	local modal, body = Screen.modal(parent, "PAUSED", nil, Vector2.new(410, 470))
	local scroll = Screen.scroll(body, UDim2.fromScale(1, 1))
	Screen.stack(scroll, 4, 8)
	Screen.label(scroll, "The timer keeps running!", { TextColor3 = Theme.Gold })
	Screen.accent(Screen.button(scroll, "RESUME", resume), Theme.Gold)
	Screen.button(scroll, "HOW TO PLAY", help)
	Screen.button(scroll, "SETTINGS", settings)
	if pass then
		Screen.button(scroll, "PASS PROMPT", pass)
	end
	if report then
		Screen.button(scroll, "REPORT PROMPT", report)
	end
	Screen.accent(Screen.button(scroll, "LEAVE CLIMB", leave), Theme.Danger)
	return modal
end

return Pause
