--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local RankedUi = require(script.Parent.RankedUi)
local Toolbar = require(script.Parent.Toolbar)

local Waiting = {}

-- Where a pet stands on the card: the top of its name sign, in px of a layer this high.
function Waiting.beam(height: number): number
	return height * 0.65 - 66 - 35 - Screen.cell()
end

function Waiting.create(parent: Instance, phase: string, payload: { [string]: any }, home: () -> ())
	if phase == "Gather" and payload.ranked then
		-- Ranked 1v1: VS face-off instead of the party card (no Home button; leaving forfeits).
		return RankedUi.vs(parent, payload)
	end
	local card = Screen.panel(parent, {
		Name = phase,
		Position = UDim2.fromScale(0.5, 0.65),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, -76, 0, 132),
		BackgroundColor3 = Theme.Slate,
		Skin = "board",
		SkinOptions = {},
	}, Theme.GoldEdge)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(440, 132), Parent = card })
	Screen.sign(
		card,
		if phase == "Gather"
			then (if payload.code then `PARTY CODE {payload.code}` else "PARTY GATHERING")
			else "MATCH IN PROGRESS",
		{
			Position = UDim2.fromOffset(0, -12) + UDim2.fromScale(0.5, 0),
			Size = UDim2.new(1, -90, 0, 46),
			MaxTextSize = 21,
		}
	)
	local detail =
		Screen.label(card, "", { Position = UDim2.fromOffset(16, 22), Size = UDim2.new(1, -32, 0, 34) })
	local back = Screen.button(
		card,
		"HOME",
		home,
		{ Size = UDim2.new(1, -44, 0, 48), Position = UDim2.fromOffset(22, 66), Cue = "ui_back_close" }
	)
	Toolbar.mark(back, "home", 2)
	return function()
		if phase == "Gather" then
			local seconds = math.max(0, math.ceil(payload.endsAt - workspace:GetServerTimeNow()))
			detail.Text = `{payload.count} ready · Starting in {seconds}s`
		else
			detail.Text = "You’ll join at the next prompt."
		end
	end
end

return Waiting
