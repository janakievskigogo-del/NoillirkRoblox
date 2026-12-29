--!strict
-- The lobby's Ranked board on the right edge, framed in the player's own rank. The whole board opens the match window;
-- its badge opens the list of all ranks.

local Shared = game:GetService("ReplicatedStorage").Shared
local Ranked = require(Shared.Ranked)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local RankArt = require(script.Parent.Parent.RankArt)
local Ui = require(script.Parent.Parent.Ui)
local RankBadge = require(script.Parent.RankBadge)

local RankBoard = {}

local ROMAN = { "I", "II", "III" }
local HEAVY = Enum.Font.BuilderSansExtraBold
local GREY = Color3.fromHex("#AEB8CA")
local STEP = 1 / 30 -- the shine and sparkles move this often

-- Sizes in art cells, measured from the top of the board. `text` values are px per cell.
type Plan = {
	w: number,
	h: number,
	plateW: number,
	plateH: number,
	plateUp: number,
	badge: number, -- badge scale per cell
	badgeY: number,
	nameY: number,
	barY: number,
	barH: number, -- 0: no bar and no line under it
	barIn: number,
	subY: number,
	buttonH: number,
	buttonIn: number,
	buttonUp: number, -- from the foot of the board
	reach: number, -- the longest wings past its side
	title: number,
	name: number,
	sub: number,
	action: number,
}
local FULL: Plan = {
	w = 98,
	h = 151,
	plateW = 56,
	plateH = 15,
	plateUp = 5,
	badge = 1,
	badgeY = 46,
	nameY = 86,
	barY = 95,
	barH = 6,
	barIn = 26,
	subY = 107,
	buttonH = 22,
	buttonIn = 22,
	buttonUp = 11,
	reach = 15,
	title = 7,
	name = 9.6,
	sub = 4.7,
	action = 8.3,
}
-- Phones: words and touch sizes stay readable, so they take more of the board.
local SMALL: Plan = {
	w = 75,
	h = 124,
	plateW = 51,
	plateH = 14,
	plateUp = 5,
	badge = 0.75,
	badgeY = 36,
	nameY = 67,
	barY = 74,
	barH = 6,
	barIn = 22,
	subY = 86,
	buttonH = 22,
	buttonIn = 20,
	buttonUp = 11,
	reach = 9,
	title = 6,
	name = 7,
	sub = 6,
	action = 7,
}
-- Upright screens: only the badge, the rank and the button.
local CARD: Plan = {
	w = 78,
	h = 80,
	plateW = 51,
	plateH = 14,
	plateUp = 5,
	badge = 0.5,
	badgeY = 25,
	nameY = 44,
	barY = 0,
	barH = 0,
	barIn = 22,
	subY = 0,
	buttonH = 22,
	buttonIn = 18,
	buttonUp = 9,
	reach = 9,
	title = 6,
	name = 6,
	sub = 6,
	action = 6.5,
}
RankBoard.FULL, RankBoard.SMALL, RankBoard.CARD = FULL, SMALL, CARD
-- Cells each rank's wings and horns reach past the side of its board (checked in HomeRanked.spec).
local WINGS = { 0, 0, 8, 9, 11, 4, 6, 15 }
local SMALL_WINGS = { 0, 0, 6, 6, 7, 4, 6, 9 }
RankBoard.WINGS, RankBoard.SMALL_WINGS = WINGS, SMALL_WINGS

-- The words under the badge: the rank, how far along its bar is, and what comes next.
function RankBoard.words(record: any): (number, string, number, string)
	local index = RankBadge.index(record) or 1
	if not record or index == 1 then
		local played = if record then record.placements else 0
		return 1, "UNRANKED", played / Ranked.PLACEMENTS, `{played} OF {Ranked.PLACEMENTS} PLACEMENTS`
	end
	local rp = record.rp
	local name = string.upper(RankBadge.names[index])
	local from, _, share = Ranked.progress(rp)
	local division = Ranked.division(rp)
	if division == 0 then
		return index, name, 1, `{Screen.format(rp)} RP`
	end
	local coming = if division < 3
		then `{name} {ROMAN[division + 1]}`
		else string.upper(RankBadge.names[index + 1]) .. (if index + 1 == #RankBadge.names
			then ""
			else " I")
	return index, `{name} {ROMAN[division]}`, share, `{rp - from} / 100 TO {coming}`
end

function RankBoard.create(parent: GuiObject, open: () -> (), openList: () -> ())
	local root = Screen.frame(parent, { Name = "RankedBoard" })
	local button = Screen.button(root, "", open, {
		Name = "Ranked",
		Skin = false,
		Outlined = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})
	-- Screen's hover would fill the whole board; only its button lights up.
	button:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if button.BackgroundTransparency ~= 1 then
			button.BackgroundTransparency = 1
		end
	end)
	local art = Screen.frame(button, { Name = "Art", Size = UDim2.fromScale(1, 1) })
	art:SetAttribute("Rest", UDim2.new())
	local plate = RankArt.plate(art, "RANKED", true)
	local badge, showBadge = RankBadge.create(art)
	-- The padlock hangs over a clean shield: this covers the dash on the Unranked badge.
	local blank = Screen.frame(art, {
		Name = "Blank",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(41, 50, 72),
		ZIndex = 2,
		Visible = false,
	})
	local name = Screen.label(art, "", {
		Name = "RankName",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Font = Enum.Font.Arcade,
		MaxTextSize = 29,
	})
	local track = Screen.frame(art, { Name = "Progress", BackgroundTransparency = 0 })
	local trough = Screen.frame(track, {
		Name = "Trough",
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("#090D16"),
	})
	local bar = Screen.frame(trough, { Name = "Fill", BackgroundTransparency = 0 })
	Screen.frame(bar, {
		Name = "Gleam",
		BackgroundTransparency = 0.55,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1 / 3),
	})
	local sub = Screen.label(art, "", {
		Name = "Next",
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextColor3 = Color3.fromHex("#D7DEEA"),
	})
	local find = Screen.frame(art, { Name = "FindMatch", AnchorPoint = Vector2.new(0.5, 0) })
	local fill = RankArt.face(find)
	local findText = Screen.label(find, "FIND MATCH", {
		Font = HEAVY,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -1),
	})
	for _, line in { name, sub, findText } do
		Screen.singleLine(line)
	end
	local list = Ui.make("TextButton", {
		Name = "RankBadge",
		Text = "",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 4,
		Parent = button,
	}) :: TextButton
	list.Activated:Connect(function()
		Sounds.press()
		Screen.pressed = list
		openList()
	end)

	local index, share = 1, 0 -- of the look that shows: a closed board is plain stone
	local real = 1
	local title, coming = "UNRANKED", ""
	local locked = false
	local plan, cell = FULL, 3
	local boardW, boardH = FULL.w, FULL.h
	local over = false

	local function tint()
		local color = RankArt.button(index)
		fill.Visible = not locked
		fill.BackgroundColor3 = if over then color:Lerp(Color3.new(1, 1, 1), 0.25) else color
	end
	for signal, on in
		{
			[button.MouseEnter] = true,
			[button.SelectionGained] = true,
			[button.MouseLeave] = false,
			[button.SelectionLost] = false,
		} :: { [any]: boolean }
	do
		signal:Connect(function()
			over = on
			tint()
		end)
	end

	-- A slow shine crosses the metal, and high ranks sparkle.
	local shineClip = Screen.frame(art, { Name = "Shine", ClipsDescendants = true, ZIndex = 2 })
	local shine: { Frame } = {}
	for i = 1, 5 do
		shine[i] = Screen.frame(shineClip, {
			Name = "Ray",
			BackgroundTransparency = 0.5,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Visible = false,
		})
	end
	local sparks: { { across: Frame, down: Frame } } = {}
	for i = 1, 6 do
		local function piece(): Frame
			return Screen.frame(art, {
				Name = "Spark",
				BackgroundTransparency = 0,
				ZIndex = 5,
				Visible = false,
			})
		end
		sparks[i] = { across = piece(), down = piece() }
	end
	local clock, last, shown = 0, 0, false
	local function still()
		if shown then
			shown = false
			for _, ray in shine do
				ray.Visible = false
			end
			for _, spark in sparks do
				spark.across.Visible, spark.down.Visible = false, false
			end
		end
	end
	local function badgeAt(up: number)
		badge.Position = UDim2.fromOffset(math.floor(boardW * cell / 2), plan.badgeY * cell + up)
	end

	local function paint()
		index = if locked then 1 else real
		RankArt.dress(art, index, { cell = cell, small = plan ~= FULL })
		plate.layout(
			index,
			math.floor(boardW * cell / 2),
			-plan.plateUp * cell,
			plan.plateW * cell,
			plan.plateH * cell,
			cell,
			math.round(plan.title * cell)
		)
		showBadge(index)
		blank.Visible = locked
		name.Text = if locked then "LOCKED" else title
		sub.Text = if locked then "HATCH YOUR EGG" else coming
		plate.label.TextColor3 = if locked then GREY else RankArt.color(index)
		name.TextColor3 = plate.label.TextColor3
		local on, ink = RankArt.button(index)
		track.BackgroundColor3 = RankArt.outline(index)
		bar.BackgroundColor3 = on
		bar.Visible = not locked and share > 0
		local long = (boardW - plan.barIn) * cell
		bar.Size = UDim2.fromOffset(math.round(long * share / cell) * cell, plan.barH * cell)
		if locked then
			Screen.dress(find, "plate", { deco = 0, cell = cell, theme = "forest" })
			findText.TextColor3 = Color3.fromHex("#7F8AA3")
		else
			Screen.dress(find, "rankbutton", { rank = index, cell = cell, theme = "forest" })
			find.BackgroundTransparency = 1
			findText.TextColor3 = ink
		end
		tint()
		still()
	end

	local function text(label: TextLabel, y: number, high: number, size: number, inset: number)
		label.Position = UDim2.fromOffset(math.floor(boardW * cell / 2), y)
		label.Size = UDim2.fromOffset((boardW - inset) * cell, high)
		local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = size
		end
	end

	return {
		root = root,
		button = button,
		badge = list,
		art = art,
		lock = function(on: boolean)
			if locked ~= on then
				locked = on
				paint()
			end
		end,
		-- The padlock hangs in the middle of the badge.
		lockSpot = function(): (UDim2, number)
			return UDim2.fromOffset(math.floor(boardW * cell / 2), (plan.badgeY + 2) * cell),
				(if plan == FULL then 4 / 3 else 1) * cell
		end,
		-- Px the look on show reaches past the board's right side.
		reach = function(): number
			return (if plan == FULL then WINGS else SMALL_WINGS)[index] * cell
		end,
		update = function(record: any)
			real, title, share, coming = RankBoard.words(record)
			paint()
		end,
		-- Size in cells: a low screen squeezes the board from the middle, a very narrow one from its sides.
		layout = function(chosen: Plan, size: number, wide: number, high: number)
			plan, cell, boardW, boardH = chosen, size, wide, high
			local px = cell
			local width, height = boardW * px, boardH * px
			root.Size = UDim2.fromOffset(width, height)
			local squeeze = math.min(0, boardH - plan.h) * px
			track.Visible, sub.Visible = plan.barH > 0, plan.barH > 0
			local side = math.round(64 * plan.badge * px)
			badge.Size = UDim2.fromOffset(side, side)
			badgeAt(0)
			blank.Position = badge.Position - UDim2.fromOffset(0, math.round(side * 2 / 64))
			blank.Size = UDim2.fromOffset(math.round(side * 32 / 64), math.round(side * 12 / 64))
			list.Position = badge.Position
			list.Size = UDim2.fromOffset(width - 24 * px, side)
			local barX = math.floor(plan.barIn / 2) * px
			local barY = plan.barY * px + squeeze
			track.Position = UDim2.fromOffset(barX - px, barY - px)
			track.Size = UDim2.fromOffset((boardW - plan.barIn + 2) * px, (plan.barH + 2) * px)
			trough.Position = UDim2.fromOffset(px, px)
			trough.Size = UDim2.fromOffset((boardW - plan.barIn) * px, plan.barH * px)
			text(
				name,
				plan.nameY * px + squeeze,
				math.round(plan.name * px) + 4,
				math.round(plan.name * px),
				22
			)
			text(
				sub,
				plan.subY * px + squeeze,
				math.round(plan.sub * px) + 4,
				math.round(plan.sub * px),
				if plan == FULL then 28 else 25
			)
			find.Position =
				UDim2.fromOffset(math.floor(boardW * px / 2), height - (plan.buttonUp + plan.buttonH) * px)
			find.Size = UDim2.fromOffset((boardW - plan.buttonIn) * px, plan.buttonH * px)
			fill.Size = UDim2.new(1, -8 * px, 1, -8 * px)
			findText.Size = UDim2.fromOffset((boardW - plan.buttonIn - 12) * px, (plan.buttonH - 8) * px)
			local limit = findText:FindFirstChildOfClass("UITextSizeConstraint")
			if limit then
				limit.MaxTextSize = math.round(plan.action * px)
			end
			shineClip.Position = UDim2.fromOffset(3 * px, px)
			shineClip.Size = UDim2.fromOffset((boardW - 6) * px, 5 * px)
			for _, ray in shine do
				ray.Size = UDim2.fromOffset(3 * px, px)
			end
			paint()
		end,
		tick = function(dt: number)
			clock += dt
			if locked or Screen.reduceMotion then
				still()
				badgeAt(0)
				return
			end
			if clock - last < STEP then
				return
			end
			last = clock
			shown = true
			badgeAt(math.round(math.sin(clock * 1.6 + index)) * math.floor(cell * 0.67))
			local u = (clock * 0.22 + index * 0.13) % 1.6
			for j, ray in shine do
				local on = index > 2 and u < 1
				if ray.Visible ~= on then
					ray.Visible = on
				end
				if on then
					local x = math.round(u * (boardW + 20) - 10) - j
					ray.Position = UDim2.fromOffset(x * cell, (j - 1) * cell)
				end
			end
			local count = if index == 8 then 6 elseif index > 5 then 4 else 0
			for i, spark in sparks do
				local z = 0
				if i <= count then
					z = math.sin(((clock * 0.45 + i * 0.29) % 1) * math.pi)
				end
				local across, down = spark.across, spark.down
				if across.Visible ~= (z > 0.3) then
					across.Visible = z > 0.3
				end
				if down.Visible ~= (z > 0.7) then
					down.Visible = z > 0.7
				end
				if z > 0.3 then
					local a = i * 2.4 + index
					local reach = plan.badge
					local x = math.floor(boardW / 2 + math.cos(a) * 34 * reach)
					local y = math.floor(plan.badgeY + math.sin(a) * 24 * reach)
					local big = if z > 0.7 then 1 else 0
					local color = if index == 7 then Color3.fromHex("#FFD24D") else Color3.new(1, 1, 1)
					across.BackgroundColor3, down.BackgroundColor3 = color, color
					across.Position = UDim2.fromOffset((x - big) * cell, y * cell)
					across.Size = UDim2.fromOffset((1 + 2 * big) * cell, cell)
					down.Position = UDim2.fromOffset(x * cell, (y - 1) * cell)
					down.Size = UDim2.fromOffset(cell, 3 * cell)
				end
			end
		end,
	}
end

return RankBoard
