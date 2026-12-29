--!strict
-- One modal for setup, queue, face-off and settlement. Only the owner sends requests.
local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Ranked = require(Shared.Ranked)
local Topics = require(Shared.Topics)
local Config = require(Shared.Config)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Mascot = require(script.Parent.Parent.Mascot)
local buildMascot = require(script.Parent.Parent.Mascots)
local Preview = require(script.Parent.Parent.Preview)
local RankArt = require(script.Parent.Parent.RankArt)
local Badge = require(script.Parent.RankBadge)
local State = require(script.Parent.DuelState)
local A = require(script.Parent.DuelArt)
local GuiService = game:GetService("GuiService")
local hex = Color3.fromHex
local fmt = Screen.format
local text, box = A.text, A.box
local left, right = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local Window = {}

-- One player's card in the frame of their own rank: the name on its plate, the pet, the badge and the rank. A player
-- not known yet gets plain stone and a "?". cell: px per art cell; wide cards put the badge beside the pet.
local function card(
	parent: Frame,
	row: any,
	other: any,
	mine: boolean,
	x: number,
	y: number,
	w: number,
	h: number,
	cell: number
)
	local art = math.max(cell, 2)
	local index = row and row.badge or 1
	local grand = h >= 230 -- the face-off
	local thick = if grand then 8 else 5
	local frame = box(parent, if mine then "You" else "Rival", x, y, w, h, hex("141E30"))
	frame.BackgroundTransparency = if Screen.skin then 1 else 0
	RankArt.dress(frame, index, {
		cell = art,
		thick = thick,
		plain = not grand,
		small = w < 300,
	})
	local rim = (thick + 3) * art -- frame, inlay and outline
	local plateH = if grand then (if art == 3 then 45 else 30) else 28
	local name = RankArt.plate(frame, A.display(row, other))
	name.label.TextColor3 = if mine then A.cyan elseif row then A.pink else A.cream
	name.layout(
		index,
		math.floor(w / 2),
		-math.floor(plateH / 3),
		math.min(w - 2 * thick * art, if grand and art == 3 then 249 else 150),
		plateH,
		art,
		if grand and art == 3 then 22 else 15,
		h < 105
	)
	local inner = plateH - math.floor(plateH / 3)
	local top, bottom = math.max(rim, inner) + 2, h - rim
	local wide = not grand and w >= 190
	local textSize = if grand and art == 3 then 24 elseif w < 150 then 12 else 15
	local textH = textSize + 6
	-- Where the pet, the badge and the rank go.
	local petX, petW, petTop, petBottom, badgeX, badgeY, side, textX, textW, textY
	if wide then
		petX, petW, petTop, petBottom = w * 0.3, w * 0.4 - rim / 2, top, bottom - 3
		badgeX = w * 0.69
		side = math.min(64, bottom - top - textH - 4)
		textW = w * 0.52 - rim / 2
		textX = badgeX - textW / 2
		textY = (top + bottom) / 2 + side / 2 - textH / 2 + 2
		badgeY = textY - side / 2 - 1
	else
		side = if grand and art == 3 then 128 elseif grand then 64 else 24
		textW, textX = w - 2 * rim, rim
		textY = bottom - textH - (if grand then 14 else 0)
		badgeX, badgeY = w / 2, textY - side / 2 - (if grand then 8 else 0)
		petX, petW, petTop, petBottom = w / 2, w - 2 * rim - 12, top + 2, badgeY - side / 2 - 2
	end
	if row and row.mascot then
		local holder = box(frame, "Portrait", petX, 0, 1, 1)
		local bounds = Mascot.royalIdleBounds(row.mascot)
			or Mascot.wideArtBounds(row.mascot)
			or (if row.mascot == "Capybara" or row.mascot == "SkyFrog"
				then Rect.new(-27, -18, 27, 32)
				else nil)
			or Rect.new(-68, -58, 68, 55)
		local scale = math.min((petBottom - petTop) / bounds.Height, petW / bounds.Width, 4)
		local cy = (petTop + petBottom) / 2
		holder.Position = UDim2.fromOffset(
			petX - (bounds.Min.X + bounds.Max.X) * scale / 2,
			cy - (bounds.Min.Y + bounds.Max.Y) * scale / 2
		)
		Ui.make("UIScale", { Parent = holder, Scale = scale })
		local _, animate = buildMascot(holder, row.mascot)
		Preview.animate(holder, parent, function(dt)
			animate(dt, "idle")
		end)
	else
		local size = math.min(petBottom - petTop, 90)
		text(
			frame,
			"?",
			petX - petW / 2,
			(petTop + petBottom - size) / 2,
			petW,
			size,
			size,
			A.cream,
			Theme.Title
		)
	end
	if row and row.badge then
		A.badge(frame, index, badgeX, badgeY, side)
		text(
			frame,
			string.upper(Badge.names[index]),
			textX,
			textY,
			textW,
			textH,
			textSize,
			RankArt.color(index),
			if grand then Theme.Title else Theme.BodyBold
		)
	else
		text(
			frame,
			if mine then "LOADING" else "MATCHED BY RANK",
			textX,
			if wide then (top + bottom) / 2 - textH / 2 else textY,
			textW,
			textH,
			textSize - 1,
			A.muted
		)
	end
end

-- The wooden plate between two cards.
local function versus(parent: Frame, x: number, y: number, size: number, cell: number)
	local plate = Screen.panel(parent, {
		Name = "VersusPlate",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.LobbyNavy,
		ZIndex = 4,
		SkinOptions = { deco = 0, cell = math.max(cell, 2) },
	}, Theme.GoldEdge)
	A.rect(plate, x, y, size, size)
	text(plate, "VS", 0, 0, size, size - 2, math.floor(size * 0.4), A.gold, Theme.Title)
end

-- MATCH FOUND: the whole screen belongs to the two players. Returns the label that counts down.
local function faceoff(parent: Frame, me: any, other: any, topic: string): TextLabel
	local size = parent.AbsoluteSize
	local grand = size.X >= 1000 and size.Y >= 560
	local cell = if grand then 3 else 2
	local narrow = size.X < 520
	local signH = if grand then 72 else 48
	local sign = Screen.panel(parent, {
		Name = "Topic",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.Slate,
		SkinOptions = { deco = 0, cell = cell },
	}, Theme.GoldEdge)
	local signW = math.min(size.X - 24, if grand then 420 else 270)
	A.rect(sign, size.X / 2, 4, signW, signH)
	Screen.hang(sign, 40)
	text(sign, "YOUR TOPIC", 16, if grand then 10 else 6, signW - 32, 16, if grand then 15 else 12, A.muted)
	local titleH = if grand then 32 else 22
	text(
		sign,
		topic,
		16,
		signH - titleH - (if grand then 10 else 6),
		signW - 32,
		titleH,
		if grand then 25 else 17,
		A.gold,
		Theme.Title
	)
	local gap = if grand then 150 elseif narrow then 12 else 92
	local _, free = Screen.clear(size, 0)
	local w = math.floor(math.min(if grand then 390 else 230, (free - gap - (if narrow then 20 else 52)) / 2))
	local cx = Screen.clear(size, 2 * w + gap + 44)
	sign.Position = UDim2.fromOffset(cx, 4)
	local top = signH + (if grand then 52 else 26)
	local vs = if grand then 96 elseif narrow then 44 else 54
	local countH = if grand then 48 else 36
	local below = if narrow then vs + countH + 24 else if grand then 26 else 8
	local h = math.floor(math.min(size.Y - top - below, w * (if narrow then 1.7 else 1.27)))
	if not narrow then
		top += math.floor(math.max(0, size.Y - top - below - h) * 0.4)
	end
	card(parent, me, other, true, math.floor(cx - gap / 2 - w), top, w, h, cell)
	card(parent, other, me, false, math.ceil(cx + gap / 2), top, w, h, cell)
	-- Upright phones have no room between the cards: the plate and the count sit under them.
	local vy = if narrow then top + h + 12 + vs / 2 else top + h / 2 - countH / 2
	versus(parent, cx, vy, vs, cell)
	local count = Screen.panel(parent, {
		Name = "Countdown",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.LobbyNavy,
		ZIndex = 4,
		SkinOptions = { deco = 0, cell = cell },
	}, Theme.GoldEdge)
	local countW = if grand then 126 elseif narrow then 170 else 86
	A.rect(count, cx, vy + vs / 2 + (if grand then 14 else 8), countW, countH)
	return text(count, "", 8, 0, countW - 16, countH - 2, if grand then 19 else 14, A.cream)
end

local function progress(
	parent: Frame,
	y: number,
	w: number,
	h: number,
	r: any,
	result: any,
	info: any,
	id: number
)
	local idx = Badge.index(r)
	if not idx then
		text(parent, "Loading rank…", 0, y, w, h, 16, A.muted)
		return
	end
	local small = w < 440 or h < 80
	local size = if small then math.min(48, h - 18) else 64
	local edge = if w < 440 then 63 else 94
	local mid = w - edge * 2
	if idx == #Badge.names then
		local pos = "—"
		local rows = info.boards and info.boards.ranked or {}
		for n, row in rows do
			if row.userId == id then
				pos = "#" .. n
				break
			end
		end
		local offline = game:GetService("RunService"):IsStudio() and not Config.StudioSaves
		local last = rows[100]
		if
			pos == "—"
			and not offline
			and last
			and info.online
			and info.online < 100
			and r.matches > 0
			and (r.rp < last.value or (r.rp == last.value and id > last.userId))
		then
			pos = "100+"
		end
		for i, caption in { "THIS SEASON", if offline then "LOCAL BOARD" else "LEADERBOARD" } do
			local x = if i == 1 then 0 else w * 0.65
			text(parent, caption, x, y + h / 2 - 23, w * 0.35, 18, 13, A.muted)
			text(
				parent,
				if i == 1 then fmt(r.rp) .. " PTS" else pos,
				x,
				y + h / 2 - 5,
				w * 0.35,
				30,
				24,
				if i == 1 then A.cream else A.gold
			)
			box(parent, "Divider", w * (if i == 1 then 0.35 else 0.65), y + h / 2 - 20, 1, 40, hex("323740"))
		end
		A.badge(parent, idx, w / 2, y + size / 2, size)
		text(parent, Badge.names[idx], w * 0.35, y + size, w * 0.3, 18, 15, Badge.colors[idx])
		return
	end
	for n = 0, 1 do
		local x = if n == 0 then edge / 2 else w - edge / 2
		A.badge(parent, idx + n, x, y + size / 2, size)
		text(
			parent,
			Badge.names[idx + n],
			x - edge / 2,
			y + size,
			edge,
			18,
			if small then 13 else 16,
			Badge.colors[idx + n]
		)
	end
	local placement = idx == 1
	local floor = if placement then 0 else Ranked.Tiers[idx - 1].min
	local goal = if placement then Ranked.PLACEMENTS else Ranked.Tiers[idx].min
	local value = if placement then r.placements else r.rp
	local remaining = goal - value
	local msg = if placement
		then tostring(remaining) .. " placement " .. (if remaining == 1 then "match" else "matches") .. " left"
		else '<font color="#F5C642">' .. fmt(remaining) .. " RP</font> to " .. Badge.names[idx + 1]
	local caption = text(
		parent,
		msg,
		edge,
		y + 1,
		mid,
		21,
		if small then 14 else 16,
		if placement then A.gold else A.cream
	)
	caption.RichText = true
	local cy = y + math.floor(h / 2)
	local bar = box(parent, "Progress", edge, cy - 9, mid, 18, hex("0C1016"), 9)
	Ui.stroke(hex("44454B"), 1).Parent = bar
	local track = box(bar, "Track", 3, 3, mid - 6, 12, hex("353A43"), 6)
	local fill = box(track, "Gold", 0, 0, 0, 12, A.gold, 4)
	for n, color in { hex("FFDF73"), hex("C88620") } do
		box(fill, "Edge", 0, (n - 1) * 10, 0, 2, color, 1).Size = UDim2.new(1, 0, 0, 2)
	end
	local function fraction(v: number)
		return math.clamp((v - floor) / (goal - floor), 0, 1)
	end
	local previous = if not result
		then value
		elseif placement then value - 1
		elseif result.placement then floor
		else result.before
	local from, to = fraction(previous), fraction(value)
	local function set(alpha: number)
		fill.Size = UDim2.fromScale(from + (to - from) * alpha, 1)
		fill.Visible = fill.Size.X.Scale > 0
	end
	set(1)
	if result and not Screen.reduceMotion and from ~= to then
		set(0)
		local age = 0
		Preview.animate(fill, parent, function(dt)
			if age < 0.6 then
				age += dt
				set(1 - (1 - math.min(1, age / 0.6)) ^ 3)
			end
		end)
	end
	local sy = cy + (if small then 9 else 15)
	text(
		parent,
		if placement then value .. " / " .. goal else fmt(value) .. " RP",
		edge,
		sy,
		mid / 2,
		17,
		14,
		A.cream,
		Theme.Mono,
		left
	)
	text(
		parent,
		if placement then "Placements" else fmt(goal) .. " RP",
		w / 2,
		sy,
		mid / 2,
		17,
		14,
		A.cream,
		Theme.Mono,
		right
	)
end

local function button(
	parent: Frame,
	name: string,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number,
	primary: boolean,
	action: () -> ()
)
	local b = Screen.button(parent, value, action, {
		Name = name,
		Cue = if primary then "ui_primary_btn" else "ui_back_close",
		BackgroundColor3 = if primary then A.gold else Theme.PanelDeep,
		TextColor3 = if primary then hex("221708") else A.cream,
	})
	b.UISizeConstraint.MinSize = Vector2.zero
	b.UIStroke.Color = if primary then Theme.GoldEdge else hex("282323")
	local inset = if Screen.skin then 4 else 3
	A.rect(b, x + inset, y + inset, w - 2 * inset, h - 2 * inset)
	return b
end

function Window.open(
	parent: Frame,
	state: any,
	player: Player,
	profile: any,
	info: any,
	action: (string) -> ()
)
	local shade = Screen.frame(parent, {
		Name = "RankedDuel",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		ZIndex = 50,
		SelectionGroup = true,
	})
	Screen.backdrop(shade, hex("050A10"), 0.35)
	local clock: TextLabel?
	local function layout()
		local focus = GuiService.SelectedObject ~= nil
		shade:ClearAllChildren()
		clock = nil
		local mode = state.mode
		local gather = mode == "Gather"
		local setup = mode == "Setup"
		local results = mode == "Results"
		local payload = state.payload or {}
		local result = results and payload.ranked
		local title = if results
			then (if result.result == "win"
				then "VICTORY"
				elseif result.result == "draw" then "DRAW"
				else "DEFEAT")
			else "RANKED 1V1"
		local record = profile.ranked
		if results then
			record = { rp = result.rp, placements = Ranked.PLACEMENTS - result.placementsLeft, matches = 1 }
		end
		local me = state.me
			or {
				display = player.DisplayName,
				name = player.Name,
				userId = player.UserId,
				mascot = profile.equippedMascot,
			}
		me = table.clone(me)
		if results or not me.badge then
			me.badge = Badge.index(record)
		end
		local other = state.rival
		local size = parent.AbsoluteSize
		if gather then
			clock = faceoff(
				shade,
				me,
				other,
				string.upper(Topics.Labels[payload.settings.topic] or payload.settings.topic)
			)
			return
		end
		local _, free = Screen.clear(size, 0)
		local w = math.clamp(free - 18, 300, 574)
		local narrow = w < 470
		local fullH = if setup then 579 elseif results then 542 else 448
		local h = math.clamp(size.Y - 12, if setup then 344 elseif results then 318 else 286, fullH)
		-- Framed: a hanging board with the title on its sign where that fits, a thin plate on phones.
		local cell = Screen.cell()
		local reach = 8 * cell
		local signed = cell > 0 and size.Y >= fullH - 36 + 2 * reach + 22 and size.X >= w + 2 * reach
		if signed then
			fullH -= 36
			h = fullH
		else
			reach = cell
		end
		local compact = h < fullH - 45
		local scale =
			math.clamp(math.min((size.X - 6 - 2 * reach) / w, (size.Y - 6 - 2 * reach) / h), 0.01, 1)
		local panel = box(shade, "Panel", 0, 0, w - 4, h - 4, Theme.Slate, 8, Theme.PanelEdge)
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		panel.Position = UDim2.new(
			0,
			(Screen.clear(size, w + 4)),
			0.5,
			if signed then 7 elseif size.Y > h + 24 then -4 else 0
		)
		Screen.dress(panel, if signed then "board" else "plate", { deco = if signed then nil else 0 })
		if signed then
			Screen.sign(panel, title, {
				Position = UDim2.new(0.5, 0, 0, -reach // 2),
				Size = UDim2.fromOffset(300, 46),
				MaxTextSize = 24,
			})
			Screen.hang(panel, 56, reach)
		end
		Ui.make("UIScale", { Scale = scale, Parent = panel })
		local body = box(panel, "Body", -2, -2, w, h)
		local m = if narrow then 10 else 16
		local width = w - 2 * m
		local top = if compact then 36 elseif signed then 33 else 69
		local bh = if compact then 44 else 50
		local footer = h - bh - (if compact then 6 else 12)
		local ph = if compact then 64 else 88
		local heroH = if compact
			then math.clamp(h - (if setup then 244 elseif results then 218 else 185), 98, 154)
			elseif results then 171 - (fullH - h)
			else 171
		local heading = text(
			body,
			title,
			m,
			if compact then 1 else 4,
			width - 90,
			top,
			if compact then 21 else 27,
			A.gold,
			Theme.Title,
			left
		)
		heading.Visible = not signed
		if results and not signed then
			text(body, "RANKED 1V1", w - m - 94, 3, 94, top, 14, A.cream, Theme.Body, right)
		end
		local hero = box(body, "Versus", m, top, width, heroH)
		-- Room above the cards for their name plates and what stands on them.
		local above = if compact then 13 else 20
		local between = if narrow then 6 else 58
		local cardW = math.floor((width - between) / 2)
		card(hero, me, other, true, 0, above, cardW, heroH - above - 4, 2)
		card(hero, other, me, false, width - cardW, above, cardW, heroH - above - 4, 2)
		if not narrow then
			versus(hero, width / 2, above + (heroH - above) / 2, 48, 2)
		end
		local start = top + heroH
		local py = footer - ph - (if compact then 2 else 15)
		local first: TextButton?
		if setup then
			local free = py - start
			local rulesY = if free < 120 then start + 4 else start + 44
			if free >= 120 then
				text(body, "MATCH RULES", m, start + 12, width, 27, 18, A.muted, nil, left)
			end
			local rh = if free < 120 then 30 else 60
			local row =
				box(body, "Rules", m + 2, rulesY + 2, width - 4, rh - 4, Theme.SlateRaised, 6, hex("282323"))
			local col = (width - 4) / 3
			for i, str in { Ranked.ROUNDS .. " prompts", Ranked.SECONDS .. "s each", "Crowd scoring" } do
				local x = (i - 1) * col
				if i > 1 then
					box(row, "Divider", x, rh / 2 - 12, 1, 20, hex("40434B"))
				end
				text(row, str, x + 3, 0, col - 6, rh - 4, if narrow then 14 else 17)
			end
			local descY = rulesY + rh + 2
			local desc = text(
				body,
				'Same questions, one random topic. Popular answers earn more points.\nHighest score wins. <font color="#ADA793">Pets are cosmetic. No boosts.</font>',
				m + 2,
				descY,
				width - 4,
				py - descY,
				if compact then 14 else 16,
				A.cream,
				nil,
				left
			)
			desc.LineHeight = if compact or narrow then 1 else 1.25
			desc.RichText = true
			desc.TextWrapped = true
		elseif results then
			local sh = if compact then 28 else 47
			local scores = box(body, "Points", m, start, width, sh, hex("10131A"))
			local a = State.find(payload.standings, player.UserId)
			local b = other and State.find(payload.standings, other.userId)
			for n = 1, 2 do
				local entry = if n == 1 then a else b
				text(
					scores,
					if entry then fmt(entry.score) .. " pts" else "—",
					(n - 1) * width / 2,
					0,
					width / 2,
					sh,
					if compact then 20 else 27,
					if n == 1 then A.cyan else A.pink,
					Theme.Mono
				)
			end
			local summary = if result.forfeit
				then "Opponent forfeited"
				elseif not a or not b then title
				elseif result.result == "draw" then "Level on points"
				else (if result.result == "win" then "You" else A.display(other, me))
					.. " won by "
					.. math.abs(a.score - b.score)
					.. " points"
			local note = if result.shieldUsed
				then "Demotion shield used"
				elseif
					not result.forfeit and state.highlight == "YOU TOOK THE LEAD"
				then "You took the lead on the final prompt."
				else tostring(payload.prompts or 0) .. " prompts completed"
			local change = if result.placementsLeft > 0
				then record.placements .. " / " .. Ranked.PLACEMENTS
				else (if result.delta > 0 then "+" else "") .. result.delta .. " RP"
			local y = start + sh + (if compact then 3 else 15)
			local rh = math.min(62, py - y - 3)
			local row = box(body, "Outcome", m, y, width, rh, Theme.SlateRaised, 8)
			local dw = if narrow then 90 else 125
			text(row, summary, 12, 1, width - dw - 16, rh * 0.6, 16, A.cream, nil, left)
			text(row, note, 12, rh * 0.48, width - dw - 16, rh * 0.44, 15, A.muted, Theme.Body, left)
			text(
				row,
				change,
				width - dw,
				0,
				dw - 12,
				rh,
				if narrow then 21 else 26,
				if result.delta < 0 and result.placementsLeft == 0 then A.pink else A.gold,
				nil,
				right
			)
		else
			local space = footer - start
			local center = start + space / 2
			local step = math.min(34, space * 0.28)
			text(
				body,
				if mode == "Cancelling" then "Cancelling…" else "Finding an opponent…",
				m,
				center - step - 10,
				width,
				20,
				16
			)
			clock = text(body, "…", m, center - 15, width, 30, 27, A.gold, Theme.Mono)
			text(
				body,
				"You can leave the queue without losing RP.",
				m,
				center + step - 10,
				width,
				20,
				16,
				A.muted
			)
			first = button(
				body,
				"CancelSearch",
				"CANCEL SEARCH",
				m - 4,
				footer,
				width + 8,
				bh,
				false,
				function()
					action("cancel")
				end
			)
			first.Interactable = mode ~= "Cancelling"
		end
		if setup or results then
			progress(box(body, "Meter", m, py, width, ph), 0, width, ph, record, result, info, player.UserId)
			local half = width / 2 + 4
			first = button(
				body,
				"Cancel",
				if setup then "CANCEL" else "HOME",
				m - 4,
				footer,
				half,
				bh,
				false,
				function()
					action(if setup then "close" else "home")
				end
			)
			local primary = button(
				body,
				"Find",
				if setup then "FIND MATCH" else "PLAY AGAIN",
				w / 2,
				footer,
				half,
				bh,
				true,
				function()
					action(if setup then "queue" else "again")
				end
			)
			primary.Interactable = record ~= nil
			primary.Selectable = primary.Interactable
			if not primary.Interactable then
				primary.BackgroundTransparency = 0.55
			end
		end
		if focus and first then
			GuiService.SelectedObject = first
		end
	end
	local function tickClock()
		if not clock then
			return
		end
		local now = workspace:GetServerTimeNow()
		if state.mode == "Gather" then
			clock.Text = "Starts in " .. math.max(0, math.ceil(state.payload.endsAt - now)) .. "s"
		elseif state.since then
			local seconds = math.max(0, math.floor(now - state.since))
			clock.Text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
		end
	end
	layout()
	tickClock()
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	return shade, tickClock
end
return Window
