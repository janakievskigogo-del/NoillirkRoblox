--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Toolbar = require(script.Parent.Toolbar)

local Pause = {}
local NOTE = 24

function Pause.open(
	parent: Instance,
	resume: () -> (),
	help: () -> (),
	settings: () -> (),
	leave: () -> (),
	pass: (() -> ())?,
	report: (() -> ())?
): Frame
	local count = 4 + (if pass then 1 else 0) + (if report then 1 else 0)
	-- As tall as its buttons need, so the board has no empty space.
	local modal, body = Screen.modal(parent, "PAUSED", nil, Vector2.new(444, 64 + count * 64))
	Screen.seat(modal, Vector2.new(444, 64 + count * 64))
	local scroll = Screen.scroll(body, UDim2.fromScale(1, 1))
	Screen.label(scroll, "The timer keeps running!", {
		Size = UDim2.new(1, 0, 0, NOTE),
		TextColor3 = Theme.Gold,
		MaxTextSize = 18,
	})
	local buttons: { TextButton } = {}
	local function add(text: string, icon: string, action: () -> ()): TextButton
		local button = Screen.button(scroll, text, action)
		Toolbar.mark(button, icon)
		local limit = button:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = 20
		end
		table.insert(buttons, button)
		return button
	end
	Screen.accent(add("RESUME", "next", resume), Theme.Gold)
	add("HOW TO PLAY", "help", help)
	add("SETTINGS", "gear", settings)
	if pass then
		add("PASS PROMPT", "skip", pass)
	end
	if report then
		add("REPORT PROMPT", "flag", report)
	end
	Screen.accent(add("LEAVE CLIMB", "door", leave), Theme.Danger)

	-- One column where it fits; on short screens the middle buttons pair up instead of scrolling.
	local function fit()
		local size = scroll.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local single = size.Y >= NOTE + 4 + count * 52
		local paired = not single and size.X >= 340
		local rows = if paired then 2 + math.ceil((count - 2) / 2) else count
		local gap = if single and size.Y >= NOTE + 4 + count * 60 then 12 else 8
		local tall = math.clamp(math.floor((size.Y - NOTE - 8) / rows) - gap, 44, 52)
		local wide = size.X - 8
		local y = NOTE + 4
		local i = 1
		while i <= count do
			local two = paired and i > 1 and i + 1 < count
			for n = 0, if two then 1 else 0 do
				local button = buttons[i + n]
				button.Size = UDim2.fromOffset(if two then (wide - 8) // 2 else wide, tall)
				button.Position = UDim2.fromOffset(4 + n * ((wide - 8) // 2 + 8), y)
			end
			i += if two then 2 else 1
			y += tall + gap
		end
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return modal
end

return Pause
