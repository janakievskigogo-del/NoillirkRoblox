--!strict
-- Home's read-only rank window. It consumes the same snapshots as the toolbar.
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Ranked = require(Shared.Ranked)
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Badge = require(script.Parent.RankBadge)
local Toolbar = require(script.Parent.Toolbar)
local RankArt = require(script.Parent.Parent.RankArt)

local RankInfo = {}
local localOnly = game:GetService("RunService"):IsStudio() and not Config.StudioSaves
local hex = Color3.fromHex
local ivory, muted, edge = hex("F8F3E6"), hex("ACA795"), hex("282323")
local left, right = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local offset = UDim2.fromOffset
local format = Screen.format
type Row = { userId: number, name: string, value: number }
type State = {
	record: Ranked.Record?,
	rows: { Row }?,
	loading: boolean,
	board: boolean,
	scroll: number,
	global: boolean,
}

local function rect(obj: GuiObject, x: number, y: number, w: number, h: number)
	obj.Position = offset(x, y)
	obj.Size = offset(w, h)
end

local function box(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3?,
	radius: number?
)
	local f = Screen.frame(parent, { Name = name })
	rect(f, x, y, w, h)
	if color then
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 0
	end
	if radius then
		Ui.corner(radius).Parent = f
	end
	return f
end

local function label(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	color: Color3,
	align: Enum.TextXAlignment?,
	font: Enum.Font?
): TextLabel
	local text = Ui.make("TextLabel", {
		BackgroundTransparency = 1,
		Text = value,
		TextColor3 = color,
		Font = font or Theme.BodyBold,
		TextSize = size,
		TextXAlignment = align or Enum.TextXAlignment.Center,
		Parent = parent,
	}) :: TextLabel
	rect(text, x, y, w, h)
	return text
end

-- Screen.button supplies the same press, focus, debounce and sound as Home.
-- Its stroke extends outside the body. The supplied bounds include that ink.
local function button(
	parent: Instance,
	name: string,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3?,
	border: Color3?,
	stroke: number,
	action: () -> ()
)
	local b = Screen.button(parent, value, action, {
		Name = name,
		Cue = if name:find("Tab$") then "ui_tab_switch" else "ui_back_close",
		TextScaled = false,
		TextSize = 14,
		BackgroundColor3 = color or Theme.Slate,
		TextColor3 = ivory,
	})
	local limit = assert(b:FindFirstChildOfClass("UISizeConstraint"))
	limit.MinSize = Vector2.zero
	local outline = assert(b:FindFirstChildOfClass("UIStroke"))
	outline.Thickness = stroke
	outline.Color = border or edge
	local inset = if Screen.skin then stroke + 1 else stroke
	rect(b, x + inset, y + inset, w - 2 * inset, h - 2 * inset)
	return b, outline
end

local function icon(parent: Instance, x: number, y: number, size: number)
	local root, set = Badge.create(parent, true)
	root.Position = offset(x, y)
	root.Size = offset(size, size)
	return set
end

local function rpText(rp: number): string
	return format(rp) .. " RP"
end

local function position(state: State, userId: number): string
	local rows = state.rows
	if not rows then
		return "—"
	end
	for i, row in rows do
		if row.userId == userId then
			return "#" .. i
		end
	end
	local r = state.record
	if state.global and #rows == 100 and r and r.matches > 0 and r.rp > 0 then
		local last = rows[100]
		if r.rp < last.value or (r.rp == last.value and userId > last.userId) then
			return "100+"
		end
	end
	return "—"
end

local function buildAscendant(
	parent: Frame,
	state: State,
	userId: number,
	w: number,
	margin: number,
	short: boolean,
	narrow: boolean
)
	local top, height = if short then 74 else 117, if short then 83 else 126
	local band = box(parent, "Season", margin, top, w - 2 * margin, height)
	local width = w - 2 * margin
	local side = math.round(width * 0.35)
	local mid = height / 2
	local divider = if short then 36 else 48
	for _, x in { side, width - side } do
		box(band, "Divider", x, (height - divider) / 2, 1, divider, hex("323740"))
	end
	local diameter = if short then 58 elseif narrow then 74 else 86
	local y = if short then 32 else 53
	local dragon = icon(band, width / 2, y, diameter)
	if not narrow then
		for _, dx in { -58, 58 } do
			Toolbar.pixel(band, {
				"....#....",
				"...###...",
				"...###...",
				".#######.",
				"#########",
				".#######.",
				"...###...",
				"...###...",
				"....#....",
			}, Theme.Gold, offset(width / 2 + dx, y), 1)
		end
	end
	local last = #Badge.names
	label(
		band,
		Badge.names[last],
		side,
		if short then 61 else 98,
		width - 2 * side,
		18,
		if short or narrow then 14 else 16,
		Badge.colors[last]
	)
	local captionSize = if w < 335 then 11 elseif narrow then 12 else 13
	local valueSize = if narrow then 20 elseif short then 23 else 27
	local captionY = mid - (if short then 21 else 25)
	label(band, "THIS SEASON", 0, captionY, side, 16, captionSize, muted)
	label(
		band,
		if localOnly then "LOCAL BOARD" else "LEADERBOARD",
		width - side,
		captionY,
		side,
		16,
		captionSize,
		muted
	)
	local valueY = mid - (if short then 5 else 3)
	local points = label(band, "", 4, valueY, side - 8, 30, valueSize, ivory)
	points.RichText = true
	-- TextScaled overrides the smaller rich-text suffix. Only use it for overflow.
	points.TextScaled = false
	Ui.make("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = valueSize, Parent = points })
	local place = label(band, "", width - side, valueY, side, 30, valueSize, Theme.Gold)
	return function()
		local record = state.record
		band.Visible = Badge.index(record) == last
		if band.Visible and record then
			dragon(last)
			local digits = format(record.rp)
			points.TextScaled = #digits * valueSize * 0.55 + (if narrow then 24 else 32) > side - 8
			points.Text = digits .. ' <font size="' .. (if narrow then 12 else 15) .. '">PTS</font>'
			place.Text = position(state, userId)
		end
	end
end

local function buildRanks(
	parent: Frame,
	userId: number,
	state: State,
	w: number,
	footer: number,
	short: boolean,
	narrow: boolean
)
	local margin = if narrow then 11 else 17
	local paintSeason = buildAscendant(parent, state, userId, w, margin, short, narrow)
	local progress = box(parent, "Progress", 0, 0, w, footer)
	local endX = if narrow then math.min(46, math.floor(w * 0.13)) elseif short then 60 else 64
	local midX = if narrow then endX * 2 - 8 elseif short then 106 else 115
	local midW = w - 2 * midX
	local endpoint = if short then 49 elseif narrow then math.min(60, endX + 14) else 72
	local cy = if short then 106 else 170
	local function endpointView(x: number)
		local set = icon(progress, x, cy, endpoint)
		local name = label(
			progress,
			"",
			x - endX,
			cy + endpoint / 2 + 2,
			endX * 2,
			18,
			if w < 335 then 11 elseif short or narrow then 12 else 14,
			ivory
		)
		return function(i: number?)
			set(i)
			name.Text = if i then Badge.names[i] else ""
			name.TextColor3 = if i then Badge.colors[i] else Theme.Gold
		end
	end
	local current, goal = endpointView(endX), endpointView(w - endX)
	local message = label(
		progress,
		"",
		midX,
		if short then 87 elseif narrow then 142 else 139,
		midW,
		20,
		if w < 335 then 11 elseif short or narrow then 14 else 16,
		ivory
	)
	message.RichText = true
	local ty = if short then 111 elseif narrow then 170 else 168
	local th = if short then 14 else 18
	local bar = box(progress, "Bar", midX, ty, midW, th, hex("0C1016"), 10)
	Ui.stroke(hex("44454B"), 1).Parent = bar
	local track = box(bar, "Track", 3, 3, midW - 6, th - 6, hex("333842"), 6)
	local fill = box(track, "Fill", 0, 0, 0, th - 6, Theme.Gold, 4)
	for _, shine in { { 0, "FFE58A" }, { th - 8, "C38825" } } do
		local line = box(fill, "Bevel", 2, shine[1] :: number, 0, 2, hex(shine[2] :: string), 1)
		line.Size = UDim2.new(1, -4, 0, 2)
	end
	local sy = if short then 128 elseif narrow then 194 else 195
	local lo = label(
		progress,
		"",
		midX,
		sy,
		midW / 2,
		17,
		if narrow then 11 elseif short then 12 else 14,
		ivory,
		left,
		Theme.Mono
	)
	local hi = label(progress, "", w / 2, sy, midW / 2, 17, lo.TextSize, hex("C4BEAD"), right, Theme.Mono)
	local gridY = if short then 181 else 273
	local subH = if short then 24 else 30
	label(
		parent,
		"RANK LADDER",
		margin,
		gridY - subH,
		w - 2 * margin,
		subH,
		if short or w < 335 then 14 else 16,
		muted,
		left
	)
	local gap = if short then 6 else 8
	local tw = (w - 2 * margin - 3 * gap) / 4
	local tileH = (footer - 7 - gridY - gap) / 2
	local tiles = {}
	for i, name in Badge.names do
		local x = margin + ((i - 1) % 4) * (tw + gap)
		local y = gridY + math.floor((i - 1) / 4) * (tileH + gap)
		local tile = box(parent, name, x + 2, y + 2, tw - 4, tileH - 4, hex("151B27"), 4)
		tile.Interactable = false
		tile.Active = false
		tile.Selectable = false
		-- Every rank shows its own frame; a gold line marks the player's.
		RankArt.dress(tile, i, { cell = 2, thick = 3, deco = 0 })
		local here = box(tile, "Here", -3, -3, tw + 2, tileH + 2, nil, 4)
		local stroke = Ui.stroke(Theme.Gold, 2)
		stroke.Parent = here
		local horizontal = short and tw >= 113
		local rim = 12 -- the frame's own width
		local inner = tileH - 4
		local nameY = if horizontal then inner / 2 - 17 else inner - rim - 31
		local size = if horizontal
			then math.min(41, inner - 2 * rim + 6)
			else math.clamp(nameY - rim - 1, 12, if narrow then 49 elseif i == 8 then 59 else 55)
		local ix = if horizontal then rim + size / 2 else (tw - 4) / 2
		local iy = if horizontal then inner / 2 else rim + 1 + (nameY - rim - 1) / 2
		icon(tile, ix, iy, size)(i)
		local tx = if horizontal then rim + size + 4 else 0
		local align = if horizontal then left else nil
		local fontSize = if tw < 75 then 10 elseif short or narrow then 12 else 14
		label(tile, name, tx, nameY, tw - 4 - tx, 17, fontSize, Badge.colors[i], align)
		label(
			tile,
			if i == 1 then "—" else rpText(Ranked.Tiers[i - 1].min),
			tx,
			nameY + 17,
			tw - 4 - tx,
			14,
			if short or tw < 75 then 10 elseif narrow then 11 else 12,
			hex("C7C3B9"),
			align,
			Theme.Mono
		)
		tiles[i] = { frame = tile, stroke = stroke }
	end
	return function()
		local record = state.record
		local i = Badge.index(record)
		for n, tile in tiles do
			tile.stroke.Enabled = i == n
		end
		paintSeason()
		progress.Visible = i ~= #Badge.names
		if not progress.Visible then
			return
		end
		current(i)
		goal(if i then i + 1 else nil)
		local fraction = 0
		if not i or not record then
			message.Text = "Loading…"
			lo.Text, hi.Text = "", ""
		elseif i == 1 then
			local done = math.clamp(record.placements, 0, Ranked.PLACEMENTS)
			local remaining = Ranked.PLACEMENTS - done
			message.Text = if remaining == 1 then "1 match left" else tostring(remaining) .. " matches left"
			lo.Text, hi.Text = tostring(done) .. " / " .. Ranked.PLACEMENTS, "Placements"
			fraction = done / Ranked.PLACEMENTS
		else
			local floor = Ranked.Tiers[i - 1].min
			local nextTier = Ranked.Tiers[i]
			local rp = record.rp
			message.Text = '<font color="#F4C542">'
				.. rpText(nextTier.min - rp)
				.. "</font> to "
				.. Badge.names[i + 1]
			lo.Text, hi.Text = rpText(rp), rpText(nextTier.min)
			fraction = math.clamp((rp - floor) / (nextTier.min - floor), 0, 1)
		end
		fill.Visible = fraction > 0
		fill.Size = UDim2.fromScale(fraction, 1)
		for _, child in fill:GetChildren() do
			if child:IsA("Frame") then
				child.Visible = (midW - 6) * fraction > 4
			end
		end
	end
end

local medals = { Theme.Gold, hex("D6E4FA"), hex("FFAA72") }
local function buildBoard(
	parent: Frame,
	state: State,
	userId: number,
	w: number,
	footer: number,
	short: boolean,
	narrow: boolean
)
	local margin = if narrow then 10 else 16
	local width = w - margin * 2
	local tiny = w < 340
	local pad = if narrow then 7 else 13
	local nameX = if narrow then (if tiny then 42 else 51) else 77
	local rankX = math.floor(width * (if narrow then 0.505 else 0.5))
	local badgeSize = if tiny then 22 elseif narrow then 26 else 34
	local scoreW = if tiny then 44 elseif narrow then 52 else 80
	local top = if short then 74 else 117
	local start = if short then 101 else 158
	local pinY = footer - (if short then 44 else 57)
	local listH = pinY - start - (if short then 3 else 7)
	local rowH = if short then 37 else 44
	local step = rowH + 3
	local function columns(frame: Frame, h: number, header: boolean)
		local size = if narrow then 12 else 13
		local pos = label(
			frame,
			"#",
			pad,
			0,
			nameX - pad,
			h,
			if header then size elseif tiny then 11 else 14,
			muted,
			left
		)
		local name = label(
			frame,
			"PLAYER",
			nameX,
			0,
			rankX - nameX - 5,
			h,
			if header then size elseif narrow then 12 else 14,
			muted,
			left
		)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local x = rankX + (if header then 0 elseif narrow then badgeSize + 3 else 41)
		local tier = label(
			frame,
			"RANK",
			x,
			0,
			width - pad - scoreW - x,
			h,
			if header then size elseif tiny then 10 elseif narrow then 11 else 13,
			muted,
			left
		)
		local score = label(
			frame,
			"RP",
			width - pad - scoreW,
			0,
			scoreW,
			h,
			if header then size elseif narrow then 12 else 15,
			muted,
			right,
			if header then Theme.BodyBold else Theme.Mono
		)
		return pos, name, tier, score
	end
	columns(box(parent, "Legend", margin, top, width, start - top), start - top, true)
	local list = Ui.make("ScrollingFrame", {
		Name = "Rows",
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = muted,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = offset(0, 0),
		Parent = parent,
	}) :: ScrollingFrame
	rect(list, margin, start, width, listH)
	local status = label(parent, "", margin, start, width, listH, 14, muted)
	local function createRow(pinned: boolean)
		local h = if pinned and not short then 50 else rowH
		local row = box(
			if pinned then parent else list,
			if pinned then "You" else "Row",
			if pinned then margin else 0,
			if pinned then pinY else 0,
			if pinned then width else width - 3,
			h,
			if pinned then hex("2B2822") else Theme.SlateRaised,
			6
		)
		if pinned then
			local border = box(row, "Border", 2, 2, width - 4, h - 4, nil, 5)
			Ui.stroke(hex("84672F"), 2).Parent = border
		end
		local pos, name, tier, score = columns(row, h, false)
		local badge = icon(row, rankX + badgeSize / 2, h / 2, badgeSize)
		name.TextColor3 = if pinned then Theme.Gold else ivory
		score.TextColor3 = name.TextColor3
		return function(i: number?, entry: Row?)
			row.Visible = pinned or entry ~= nil
			if not row.Visible then
				return
			end
			local index: number?
			if i and entry then
				row.Position = offset(0, (i - 1) * step)
				pos.Text = "#" .. i
				pos.TextColor3 = medals[i] or hex("D2CFC6")
				name.Text = entry.name
				score.Text = format(entry.value)
				-- Remote rows only carry RP. Preserve their server order and use the
				-- local placement state only for the current player's own row.
				index = if entry.userId == userId
					then Badge.index(state.record)
					else Ranked.tierIndex(entry.value) + 1
			else
				pos.Text = position(state, userId)
				pos.TextColor3 = Theme.Gold
				name.Text = "You"
				index = Badge.index(state.record)
				score.Text = if state.record and index ~= 1 then format(state.record.rp) else "—"
			end
			badge(index)
			tier.Text = if index then Badge.names[index] else "—"
			tier.TextColor3 = if index then Badge.colors[index] else muted
		end
	end
	local pin = createRow(true)
	-- Keep only visible rows plus one spare, including on the strip fallback.
	local pool = {}
	for i = 1, math.ceil(listH / step) + 1 do
		pool[i] = createRow(false)
	end
	local function draw()
		if not state.board then
			return
		end
		local first = math.max(0, math.floor(state.scroll / step))
		for j, render in pool do
			local i = first + j
			render(i, if state.rows then state.rows[i] else nil)
		end
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		state.scroll = list.CanvasPosition.Y
		draw()
	end)
	return function()
		local count = if state.rows then #state.rows else 0
		status.Visible = count == 0
		status.Text = if state.loading
			then "Loading…"
			elseif not state.rows then "Leaderboard unavailable"
			elseif localOnly then "No local scores yet"
			else "No scores yet"
		local canvas = math.max(0, count * step - 3)
		state.scroll = math.clamp(state.scroll, 0, math.max(0, canvas - listH))
		list.CanvasSize = offset(0, canvas)
		list.CanvasPosition = Vector2.new(0, state.scroll)
		pin(nil, nil)
		draw()
	end
end

function RankInfo.open(parent: Frame, userId: number, close: () -> (), focus: boolean)
	local shade = Screen.frame(
		parent,
		{ Name = "RankInfo", Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 50, SelectionGroup = true }
	)
	Screen.backdrop(shade, hex("06090E"), 0.39)
	local state: State = { loading = true, board = false, scroll = 0, global = false }
	local refresh: () -> ()
	local function layout()
		local size = parent.AbsoluteSize
		local short = size.Y < 470
		local _, free = Screen.clear(size, 0)
		local w = math.clamp(free - 20, 300, 574)
		local narrow = w < 510
		local h = if short
			then math.clamp(size.Y - 12, 338, 378)
			else math.clamp(size.Y - 20, 496, if narrow then 578 else 564)
		-- Framed: a hanging board with the title on its sign where that fits, a thin plate on phones.
		local cell = Screen.cell()
		local reach = 8 * cell
		local signed = cell > 0 and not short and size.Y >= 460 + 2 * reach + 22 and size.X >= w + 2 * reach
		if signed then
			h = math.clamp(size.Y - 2 * reach - 22, 460, if narrow then 540 else 526)
		else
			reach = cell
		end
		local scale =
			math.clamp(math.min((size.X - 8 - 2 * reach) / w, (size.Y - 6 - 2 * reach) / h), 0.01, 1)
		local restore = focus
			or (GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(shade))
		focus = false
		shade:ClearAllChildren()
		local panel = box(shade, "Window", 0, 0, w - 4, h - 4, Theme.Slate, 8)
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		panel.Position = UDim2.new(0, (Screen.clear(size, w + 4)), 0.5, 0)
		Ui.make("UIScale", { Scale = scale, Parent = panel })
		Ui.stroke(Theme.PanelEdge, 2).Parent = panel
		Screen.dress(panel, if signed then "board" else "plate", { deco = if signed then nil else 0 })
		if signed then
			panel.Position = UDim2.new(0.5, 0, 0.5, 7)
			Screen.sign(panel, "RANKED", {
				Position = UDim2.new(0.5, 0, 0, -reach // 2),
				Size = UDim2.fromOffset(230, 46),
				MaxTextSize = 24,
			})
			Screen.hang(panel, 56, reach)
		end
		local body = box(panel, "Content", -2, -2, w, h)
		local margin = if signed then 18 elseif narrow then 11 else 14
		local tabsY = if short then 37 elseif signed then 28 else 67
		local bh = if short then 37 else 50
		local footer = h - bh - (if short then 7 else 11)
		local heading = label(
			body,
			"RANKED",
			margin,
			if short then 2 else 5,
			120,
			tabsY,
			if short then 18 else 21,
			Theme.Gold,
			left,
			Theme.Title
		)
		heading.Visible = not signed
		-- With the title on the sign, the tabs and everything under them move up into its place.
		local lift = if signed then 34 else 0
		local ranks = box(body, "Ranks", 0, -lift, w, h)
		local board = box(body, "Leaderboard", 0, -lift, w, h)
		local paintRanks = buildRanks(ranks, userId, state, w, footer + lift, short, narrow)
		local paintBoard = buildBoard(board, state, userId, w, footer + lift, short, narrow)
		local function switch(showBoard: boolean)
			state.board = showBoard
			refresh()
		end
		local half = w / 2 - margin
		local tab1 = button(
			body,
			"RanksTab",
			"RANKS",
			margin,
			tabsY,
			half,
			bh,
			Theme.Gold,
			edge,
			3,
			function()
				switch(false)
			end
		)
		local tab2 = button(
			body,
			"BoardTab",
			"LEADERBOARD",
			w / 2,
			tabsY,
			half,
			bh,
			Theme.SlateRaised,
			edge,
			3,
			function()
				switch(true)
			end
		)
		button(body, "Cancel", "CANCEL", margin - 2, footer, half + 2, bh, Theme.PanelDeep, edge, 3, close)
		local start = button(
			body,
			"StartClimb",
			"START CLIMB",
			w / 2,
			footer,
			half + 2,
			bh,
			Theme.Gold,
			Theme.GoldEdge,
			3,
			function() end
		)
		start.TextColor3 = hex("221708")
		start.Interactable = false
		start.Selectable = false
		start.Active = false
		refresh = function()
			ranks.Visible = not state.board
			board.Visible = state.board
			for i, tab in { tab1, tab2 } do
				local on = (i == 2) == state.board
				Screen.buttonColors(
					tab,
					if on then Theme.LobbyCyan else Theme.SlateRaised,
					if on then hex("201807") else ivory
				)
			end
			if state.board then
				paintBoard()
			else
				paintRanks()
			end
		end
		refresh()
		if restore then
			GuiService.SelectedObject = if state.board then tab2 else tab1
		end
	end
	layout()
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	return shade,
		function(record: Ranked.Record?, info: any)
			state.record = record
			state.rows = if info.boards then info.boards.ranked else nil
			-- A failed global read and a small global board can have the same
			-- payload. Rows beyond the server population prove a global read.
			state.global = not localOnly
				and state.rows ~= nil
				and info.online ~= nil
				and #state.rows > info.online
			state.loading = next(info) == nil
			refresh()
		end
end
return RankInfo
