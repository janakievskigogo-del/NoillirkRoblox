--!strict
-- Bespoke borders for the in-round question card when a centerpiece mascot is equipped. Every piece sits
-- outside the card edge, so the question text keeps its own contrast.
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)
local Kit = require(script.Parent.Spectacles.Kit)

local PromptFrame = { outset = 24 }

local THICK = 9
local hex = Color3.fromHex

type Cosmic = { bands: { Color3 }, stars: { Color3 }, sparkle: Color3, edge: Color3 }
local COSMIC: { [string]: Cosmic } = {
	-- Golden sun outer rim, celestial silver, cosmic purple inner bevel.
	NoillirkPrime = {
		bands = { hex("#FEF08A"), hex("#FACC15"), hex("#F1F5F9"), hex("#8A6BE0"), hex("#3B1F7A") },
		stars = { hex("#FACC15"), hex("#FEF08A") },
		sparkle = hex("#FFF7E6"),
		edge = hex("#FACC15"),
	},
	-- The 5-stripe cosmic palette, starlight outside to midnight navy inside.
	AstralSovereign = {
		bands = { hex("#FCE7F6"), hex("#DE3CD4"), hex("#9A3FB3"), hex("#3C0784"), hex("#000868") },
		stars = { hex("#DE3CD4"), hex("#FCE7F6") },
		sparkle = hex("#FCE7F6"),
		edge = hex("#DE3CD4"),
	},
}
local WOOD = { hex("#E9B27A"), hex("#C47F45"), hex("#9A5A2C"), hex("#6E3B1A") }

local function box(parent: Instance, name: string, tint: Color3, z: number): Frame
	return Screen.frame(parent, {
		Name = name,
		BackgroundColor3 = tint,
		BackgroundTransparency = 0,
		ZIndex = z,
	})
end

-- Hard-stepped keys so each band reads as a crisp row of pixels rather than a blur.
-- Two keys per band, and Roblox allows at most 20 keypoints.
local function stepped(colors: { Color3 }): ColorSequence
	assert(#colors <= 10, "too many bands for one gradient")
	local keys = {}
	for i, color in colors do
		local from, to = (i - 1) / #colors, i / #colors
		table.insert(keys, ColorSequenceKeypoint.new(if i == 1 then 0 else from + 0.001, color))
		table.insert(keys, ColorSequenceKeypoint.new(if i == #colors then 1 else to, color))
	end
	return ColorSequence.new(keys)
end

-- Four bars wrapped just outside the card. Rotations point each gradient from outer to inner edge.
local function border(holder: Frame, colors: ColorSequence, grain: boolean): { Frame }
	local sides = {
		{ UDim2.fromOffset(-THICK, -THICK), UDim2.new(1, THICK * 2, 0, THICK), 90 },
		{ UDim2.new(0, -THICK, 1, 0), UDim2.new(1, THICK * 2, 0, THICK), -90 },
		{ UDim2.fromOffset(-THICK, 0), UDim2.new(0, THICK, 1, 0), 0 },
		{ UDim2.fromScale(1, 0), UDim2.new(0, THICK, 1, 0), 180 },
	}
	local bars = {}
	for i, side in sides do
		local bar = box(holder, "FrameBar", Color3.new(1, 1, 1), 2)
		bar.Position, bar.Size = side[1], side[2]
		-- Wood grain runs along each plank instead of across its thickness.
		local rotation = if grain then (if i <= 2 then 0 else 90) else side[3]
		Ui.make("UIGradient", { Color = colors, Rotation = rotation, Parent = bar })
		bars[i] = bar
	end
	return bars
end

local function star(parent: Instance, tint: Color3, size: number): Frame
	local holder = box(parent, "FrameStar", tint, 4)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, 3)
	local cross = box(holder, "FrameStar", tint, 4)
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)
	cross.Size = UDim2.fromOffset(3, size)
	local core = box(holder, "FrameStar", Color3.new(1, 1, 1), 5)
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(5, 5)
	core.Rotation = 45
	return holder
end

local CORNERS = { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }

local function cosmic(holder: Frame, theme: Cosmic): (number) -> ()
	border(holder, stepped(theme.bands), false)
	local corners: { Frame } = {}
	for i, corner in CORNERS do
		local mark = star(holder, theme.stars[i % 2 + 1], 17)
		mark.Position =
			UDim2.new(corner.X, (corner.X * 2 - 1) * THICK / 2, corner.Y, (corner.Y * 2 - 1) * THICK / 2)
		corners[i] = mark
	end
	local sparkles: { Frame } = {}
	for i = 1, 6 do
		sparkles[i] = star(holder, theme.sparkle, 7)
	end
	return function(clock: number)
		local size = holder.AbsoluteSize
		for i, mark in corners do
			mark.Rotation = math.sin(clock * 1.3 + i) * 12
		end
		local perimeter = 2 * (size.X + size.Y)
		for i, sparkle in sparkles do
			-- Drift around the rim just outside the border, twinkling as they go.
			local d = ((clock * 0.025 + i / #sparkles) % 1) * perimeter
			local x, y
			if d < size.X then
				x, y = d, -THICK - 8
			elseif d < size.X + size.Y then
				x, y = size.X + THICK + 8, d - size.X
			elseif d < 2 * size.X + size.Y then
				x, y = size.X - (d - size.X - size.Y), size.Y + THICK + 8
			else
				x, y = -THICK - 8, size.Y - (d - 2 * size.X - size.Y)
			end
			sparkle.Position = UDim2.fromOffset(x, y)
			local glow = math.max(0, math.sin(clock * 2.6 + i * 1.7))
			sparkle.Visible = glow > 0.05
			sparkle.Rotation = clock * 40 + i * 20
			local alpha = 1 - glow * 0.9
			sparkle.BackgroundTransparency = alpha
			for _, child in sparkle:GetChildren() do
				if child:IsA("Frame") then
					child.BackgroundTransparency = alpha
				end
			end
		end
	end
end

local function carved(holder: Frame): (number) -> ()
	-- Planks with streaked grain, a lit top lip and a shadowed inner lip.
	local grain = {}
	for i = 1, 9 do
		table.insert(grain, WOOD[(i * 5) % 3 + 1])
	end
	border(holder, stepped(grain), true)
	for _, lip in
		{
			{
				UDim2.fromOffset(-THICK, -THICK),
				UDim2.new(1, THICK * 2, 0, 1),
				WOOD[1]:Lerp(Color3.new(1, 1, 1), 0.35),
			},
			{ UDim2.fromOffset(0, -1), UDim2.new(1, 0, 0, 1), WOOD[4] },
			{ UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, 1), WOOD[4] },
		}
	do
		local edge = box(holder, "WoodLip", lip[3], 3)
		edge.Position, edge.Size = lip[1], lip[2]
	end
	-- Notched corners: a dark cut with a pale chip on its lit side.
	for _, corner in CORNERS do
		local notch = box(holder, "WoodNotch", WOOD[4]:Lerp(Color3.new(0, 0, 0), 0.4), 3)
		notch.AnchorPoint = corner
		notch.Position = UDim2.new(corner.X, (corner.X * 2 - 1) * THICK, corner.Y, (corner.Y * 2 - 1) * THICK)
		notch.Size = UDim2.fromOffset(THICK, THICK)
		local chip = box(notch, "WoodChip", WOOD[1], 3)
		chip.Size = UDim2.fromOffset(2, 2)
	end
	-- Miniature carved bat resting across the lower-right corner at a lively tilt.
	local bat = Screen.frame(holder, {
		Name = "CornerBat",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -16, 1, 2),
		Size = UDim2.fromOffset(42, 9),
		ZIndex = 4,
	})
	local handle = box(bat, "BatHandle", WOOD[3], 4)
	handle.AnchorPoint = Vector2.new(0, 0.5)
	handle.Position = UDim2.fromScale(0, 0.5)
	handle.Size = UDim2.fromOffset(18, 4)
	local barrel = box(bat, "BatBarrel", Color3.new(1, 1, 1), 4)
	barrel.AnchorPoint = Vector2.new(1, 0.5)
	barrel.Position = UDim2.fromScale(1, 0.5)
	barrel.Size = UDim2.fromOffset(26, 9)
	Ui.make("UIGradient", { Color = stepped({ WOOD[1], WOOD[2], WOOD[3] }), Rotation = 90, Parent = barrel })
	Ui.make("UIStroke", { Color = WOOD[4], Thickness = 1, Parent = barrel })
	Ui.make("UIStroke", { Color = WOOD[4], Thickness = 1, Parent = handle })
	local taps: { Frame } = {}
	for i = 1, 3 do
		local tap = box(holder, "BatTap", hex("#FFE7A3"), 4)
		tap.AnchorPoint = Vector2.new(0.5, 1)
		tap.Size = UDim2.fromOffset(2, 7)
		tap.Rotation = (i - 2) * 35
		taps[i] = tap
	end
	return function(clock: number)
		-- The bat taps the frame on the same drum beat as Tung-Tung's own swing.
		local beat = (clock * Kit.drumFrequency - Kit.drumStrikePhase) % 1
		local hit = math.max(0, 1 - beat / 0.22)
		bat.Rotation = -28 + 9 * hit
		local tip = bat.AbsolutePosition - holder.AbsolutePosition + Vector2.new(bat.AbsoluteSize.X, 0)
		for i, tap in taps do
			local a = math.rad(-90 + (i - 2) * 35)
			local reach = 10 + 6 * (1 - hit)
			tap.Position = UDim2.fromOffset(tip.X + math.cos(a) * reach, tip.Y + math.sin(a) * reach)
			tap.BackgroundTransparency = 1 - hit * 0.95
		end
	end
end

-- Returns a per-frame animator, or nil when the mascot keeps the default card.
function PromptFrame.attach(card: Frame, mascotId: string?): (((number) -> ())?, Frame?)
	local previous = card:FindFirstChild("MascotFrame")
	if previous then
		previous:Destroy()
	end
	local theme = if mascotId then COSMIC[mascotId] else nil
	local tung = mascotId == "TungTungSahur"
	local edge = card:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = if theme then theme.edge elseif tung then WOOD[4] else Theme.PromptEdge
	end
	if not theme and not tung then
		return nil, nil
	end
	local holder = Screen.frame(card, { Name = "MascotFrame", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	holder.Interactable = false
	return (if theme then cosmic(holder, theme) else carved(holder)), holder
end

return PromptFrame
