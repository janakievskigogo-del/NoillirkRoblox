--!strict
-- A hanging window placed to the pixel: the board, its sign, the two ropes and a red X in the corner. Rewards and
-- Settings fill it. Positions count from the top left corner of the board's own art.

local GuiService = game:GetService("GuiService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)

local Board = {}

export type Box = RewardArt.Box
export type Window = {
	shade: Frame,
	content: Frame, -- covers the board's art
	-- words, their colour, and a colour for the sign itself where it is not the plain dark one
	title: (string, Color3, Color3?) -> (),
	place: (Box) -> (),
}

-- An upright screen this tall is a tablet: windows hang in its middle instead of under the top row.
Board.TABLET = 900

-- How a window fits a screen: "big" on monitors and tablets, "wide" on phones held sideways, "tall" upright.
function Board.shape(size: Vector2): string
	return if Screen.cell() == 3 then "big" elseif size.X > size.Y then "wide" else "tall"
end

-- The highest a board may start: its sign stays under the top row.
function Board.top(shape: string): number
	return if shape == "big" then 32 else 19
end

-- Where a board of this height starts: the middle of the whole screen, a little lower for its sign.
function Board.middle(shade: GuiObject, shape: string, h: number): number
	local size, above = shade.AbsoluteSize, shade.AbsolutePosition.Y + GuiService:GetGuiInset().Y
	local y = math.round((size.Y + above - h) / 2) - above + 13
	return math.max(Board.top(shape), math.min(y, size.Y - h - 7))
end

function Board.open(parent: Instance, name: string, close: () -> ()): Window
	local shade = Screen.frame(parent, {
		Name = "Modal",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		ZIndex = 50,
	})
	Screen.backdrop(shade, Theme.PanelDeep, 0.35)
	local panel = Screen.panel(shade, {
		Name = "Panel",
		BackgroundColor3 = Theme.Slate,
		Active = true,
		ZIndex = 2,
		Skin = "board",
		SkinOptions = {
			seed = 2,
			small = Screen.cell() == 2,
			keepRight = if Screen.cell() == 3 then 20 else 26,
		},
	})
	local sign, words = Screen.sign(panel, name, { MaxTextSize = 24 })
	-- The colour inside the sign's frame, with a light top edge and a dark lower one.
	local tint = Screen.frame(sign, { Name = "Tint", Visible = false, ZIndex = 1 })
	local light = Screen.frame(tint, { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7 })
	local dark = Screen.frame(tint, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.72,
	})
	words.ZIndex = 3
	local ropes = Screen.hang(panel, 0, 8 * Screen.cell())
	local content = Screen.frame(shade, { Name = "Content", ZIndex = 3 })
	local x = RewardArt.button(shade, "Close", "", "red", 12, { x = 0, y = 0, w = 44, h = 44 }, close)
	x.ZIndex = 5
	local cross = RewardArt.icon(x, "cross", 0, 0, 3, false, 4)

	local function place(box: Box)
		local cell = math.max(1, Screen.cell())
		local big, tall = cell == 3, shade.AbsoluteSize.Y > shade.AbsoluteSize.X
		Screen.dress(panel, "board", { seed = 2, small = not big, keepRight = if big then 20 else 26 })
		local beam = 8 * cell
		panel.Position = UDim2.fromOffset(box.x + beam, box.y + beam)
		panel.Size = UDim2.fromOffset(box.w - 2 * beam, box.h - 2 * beam)
		content.Position, content.Size = UDim2.fromOffset(box.x, box.y), UDim2.fromOffset(box.w, box.h)
		for i, rope in ropes do
			local inset = math.round(box.w * 0.2) - beam
			rope.Position = UDim2.new(i - 1, if i == 1 then inset else -inset, 0, 6 - beam)
		end
		local wide, high = if big then 378 else math.min(238, box.w - 130), if big then 60 else 36
		sign.Size = UDim2.fromOffset(wide - 2 * cell, high - 2 * cell)
		sign.Position =
			UDim2.new(0.5, if big then 0 elseif tall then -16 else -14, 0, math.round(high * 0.05) - beam)
		tint.Position, tint.Size = UDim2.fromOffset(2 * cell, 2 * cell), UDim2.new(1, -4 * cell, 1, -4 * cell)
		light.Size, dark.Size = UDim2.new(1, 0, 0, cell), UDim2.new(1, 0, 0, cell)
		local limit = words:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = if big then 31 else 18
		end
		local side = if big then 51 else 44
		RewardArt.seat(x, {
			x = box.x + box.w - side + (if big then 3 else 0),
			y = box.y - (if big then 15 else 14),
			w = side,
			h = side,
		})
		cross.Position = UDim2.new(0.5, 0, 0.5, -cell)
		RewardArt.setIcon(cross, "cross", cell, false)
	end
	return {
		shade = shade,
		content = content,
		title = function(text: string, color: Color3, fill: Color3?)
			words.Text, words.TextColor3 = text, color
			tint.Visible = fill ~= nil
			tint.BackgroundTransparency = if fill then 0 else 1
			tint.BackgroundColor3 = fill or tint.BackgroundColor3
		end,
		place = place,
	}
end

return Board
