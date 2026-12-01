--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local RankedUi = require(script.Parent.RankedUi)

local Waiting = {}

function Waiting.create(parent: Instance, phase: string, payload: { [string]: any }, home: () -> ())
	if phase == "Gather" and payload.ranked then
		-- Ranked 1v1: VS face-off instead of the party card (no Home button; leaving forfeits).
		return RankedUi.vs(parent, payload)
	end
	local card = Screen.panel(parent, {
		Name = phase,
		Position = UDim2.fromScale(0.5, 0.74),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, -32, 0, 160),
	}, Theme.GoldEdge)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(440, 160), Parent = card })
	Screen.label(
		card,
		if phase == "Gather"
			then (if payload.code then `Party code {payload.code}` else "Party gathering")
			else "Match in progress",
		{
			Font = Theme.Title,
			TextColor3 = Theme.Gold,
			MaxTextSize = 26,
			Position = UDim2.fromOffset(8, 12),
			Size = UDim2.new(1, -16, 0, 36),
		}
	)
	local detail =
		Screen.label(card, "", { Position = UDim2.fromOffset(8, 55), Size = UDim2.new(1, -16, 0, 30) })
	Screen.button(
		card,
		"Home",
		home,
		{ Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 101) }
	)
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
