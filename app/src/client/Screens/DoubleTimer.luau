--!strict
-- The clock of a timed 2x Feathers gift, in Roblox's own top row: at the right end during a climb, beside the 3 dots in
-- the lobby, or under them on an upright phone.

local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local DoubleTimer = {}

local GOLD, WHITE = Color3.fromHex("#FFD24D"), Color3.fromHex("#F7F7F8")
local RED = Color3.fromHex("#FF8A8F") -- the last ten seconds
local MARGIN, DOTS = 16, 44
local WIDE, HIGH = 90, 34

function DoubleTimer.create(parent: GuiObject)
	local pill = Screen.frame(parent, {
		Name = "DoubleTimer",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(WIDE, HIGH),
		BackgroundColor3 = Color3.fromHex("#121215"),
		BackgroundTransparency = 0.08,
		Visible = false,
	})
	Ui.corner(20).Parent = pill
	local mark = RewardArt.words(pill, "2X", 12, HIGH / 2, 16, { align = "Left", color = GOLD })
	mark.Name = "Mark"
	local _, write = RewardArt.words(pill, "", WIDE - 12, HIGH / 2, 15, { align = "Right", color = WHITE })
	local free, top, width = 0, 0, 0
	local shown = -1

	return {
		root = pill,
		-- The same row as the 3 dots: free is what is left of it beside the gear, y its top.
		layout = function(space: number, y: number)
			free, top, width = space, y, parent.AbsoluteSize.X
		end,
		-- seconds: left, 0 hides it. beside: the 3 dots are at the end of the row. window: one is open, and there is no
		-- place for the clock under the dots. shift: how far the row is moved. hud: a climb's own boxes, which share
		-- this row on phones held sideways: the clock then stands between the progress and the score.
		update = function(seconds: number, beside: boolean, window: boolean, shift: UDim2, hud: GuiObject?)
			local under = beside and free < MARGIN + DOTS + 8 + WIDE + 8
			local right, y = MARGIN, top + (44 - HIGH) / 2
			local fits = true
			local score = hud and hud:FindFirstChild("SCORE") :: GuiObject?
			local floor = parent.AbsolutePosition.Y + top + 44
			if score and score.Visible and score.AbsolutePosition.Y < floor - 6 then
				local progress = (hud :: GuiObject):FindFirstChild("Progress") :: GuiObject?
				local to = score.AbsolutePosition.X - parent.AbsolutePosition.X
				local from = if progress and progress.Visible
					then progress.AbsolutePosition.X + progress.AbsoluteSize.X - parent.AbsolutePosition.X
					else width - free
				fits = to - from >= WIDE + 6
				right = width - to + math.min(8, math.floor((to - from - WIDE) / 2))
			end
			pill.Visible = seconds > 0 and width > 0 and fits and not (under and window)
			if not pill.Visible then
				return
			end
			if under then
				y = top + 50
			elseif beside then
				right += DOTS + 8
			end
			pill.Position = UDim2.new(1, shift.X.Offset - right, 0, shift.Y.Offset + y)
			local left = math.ceil(seconds)
			if left ~= shown then
				shown = left
				write(string.format("%d:%02d", left // 60, left % 60), if left <= 10 then RED else WHITE)
			end
		end,
	}
end

return DoubleTimer
