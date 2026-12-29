--!strict
local Config = require(game.ReplicatedStorage.Shared.Config)
local Theme = require(game.ReplicatedStorage.Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Crown = require(script.Parent.Parent.Crown)
local Mascot = require(script.Parent.Parent.Mascot)
local State = require(script.Parent.DuelState)
local A = require(script.Parent.DuelArt)
local box, text = A.box, A.text
local hex = Color3.fromHex
local left, right = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local Arena = {}

local function reveal(root: Frame, state: any, w: number, h: number, top: number, height: number)
	local p = state.payload
	local framed = Screen.skin ~= nil
	-- On phones the framed card stops short of the height pole.
	local slim = framed and h < 470
	local width = math.min(if slim then 536 else 561, w - (if slim then 186 elseif h < 470 then 155 else 28))
	local short = height < 106
	local card =
		box(root, "Reveal", (w - width) / 2, top, width, height, Theme.PromptFill, 8, Theme.PromptEdge)
	Screen.dress(card, "plate", { deco = 0, seed = 2 })
	local gap = if framed then (if short then 8 else 12) elseif short then 5 else 10
	local col = (width - gap * 3) / 2
	-- Words keep clear of the frames' thin inner lines.
	local pad = if framed then (if short then 10 else 14) else 7
	local nameY = if framed and not short then 7 else 4
	local foot = if framed then 20 else 12
	local clock = text(root, "", 0, 0, 1, 1, 16, Theme.Ink)
	local gains = {}
	for i, row in { state.me, state.rival } do
		local answer = State.find(p.players, row.userId)
		local tint = if i == 1 then A.cyan else A.pink
		local x = gap + (i - 1) * (col + gap)
		local hh = height - 2 * gap
		local cell = box(card, "Answer", x, gap, col, hh, hex("202632"), 6)
		box(cell, "Accent", 1, 0, col - 2, 3, tint, 2)
		local name = if i == 1 then "YOU" else A.display(row, state.me)
		local tier = if answer then answer.tier or "" else ""
		Screen.dress(cell, "well")
		text(cell, name, pad, nameY, col * 0.49 - pad, hh * 0.24, 15, tint, nil, left)
		text(cell, tier, col * 0.49, nameY, col * 0.51 - pad, hh * 0.24, 15, A.muted, nil, right)
		local value = if answer then answer.answer or "No answer" else "Disconnected"
		text(
			cell,
			value,
			math.max(8, pad),
			hh * 0.27,
			col - 2 * math.max(8, pad),
			hh * 0.4,
			23,
			A.cream,
			nil,
			left
		).TextWrapped =
			true
		local points = if answer then "+" .. answer.points else "—"
		text(
			cell,
			points .. " pts",
			math.max(8, pad),
			hh * (if framed then 0.63 else 0.66),
			col - 2 * math.max(8, pad),
			hh * 0.3,
			21,
			A.gold,
			Theme.Mono,
			left
		)
		if w > 510 and not short and not Screen.reduceMotion and answer then
			local gain =
				box(root, "Gain", w / 2 + (if i == 1 then -84 else 6), 100, 78, 36, Theme.Slate, 6, tint)
			text(gain, points, 0, 0, 78, 36, 22, tint, Theme.Mono)
			table.insert(gains, gain)
		end
	end
	local dw = math.min(710, w - 24)
	local dh = if short then 57 else 90
	local footer = box(root, "Status", (w - dw) / 2, h - dh - 10, dw, dh, Theme.Slate, 9, Theme.GoldEdge)
	Screen.dress(footer, "plate", { deco = 1, seed = 3 })
	local cta = math.min(152, math.floor(dw * 0.36))
	text(
		footer,
		state.highlight or "ROUND COMPLETE",
		foot,
		dh * 0.12,
		dw - cta - 2 * foot - 8,
		dh * 0.4,
		23,
		A.gold,
		Theme.Title,
		left
	)
	text(
		footer,
		"Top answer · " .. (p.board and p.board[1] and p.board[1].text or "—"),
		foot,
		dh * 0.5,
		dw - cta - 2 * foot - 8,
		dh * 0.35,
		16,
		A.cream,
		nil,
		left
	)
	local status = box(footer, "Countdown", dw - cta - 12, dh / 2 - 20, cta, 40, A.gold, 6, Theme.GoldEdge)
	-- A countdown, not a button: framed, it is a dark readout with gold words.
	Screen.dress(status, "well")
	if framed then
		clock.TextColor3 = A.gold
	end
	clock.Parent = status
	A.rect(clock, 0, 0, cta, 40)
	return function()
		local remaining = math.max(0, p.endsAt - workspace:GetServerTimeNow())
		clock.Text = (if p.finished then "RESULTS" else "NEXT") .. " · " .. math.ceil(remaining) .. "s"
		local age = workspace:GetServerTimeNow() - (p.ascentAt or p.endsAt)
		for _, gain in gains do
			gain.Visible = age < 1.25
			gain.Position = UDim2.fromOffset(gain.Position.X.Offset, 122 - math.min(1, math.max(0, age)) * 24)
		end
	end
end

function Arena.create(parent: Frame, art: Frame, state: any, localPet: any)
	local root = Screen.frame(parent, { Name = "DuelArena", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local stage = Screen.frame(art, { Name = "RivalStage", Size = UDim2.fromScale(1, 1) })
	local rival = state.rival or { name = "Opponent" }
	local me = state.me or {}
	local p = state.payload
	local pet = Mascot.create(stage)
	if rival.mascot then
		pet.colors(rival.skin or Config.Skins[1].id, rival.mascot)
	end
	pet.setCount(rival.balloons or 3, false, 0)
	if rival.userId then
		pet.champion(Crown.of(rival.userId))
	end
	local answer = State.find(p.players, rival.userId)
	local tickReveal
	local paintScore
	local last = ""
	local function layout(
		w: number,
		h: number,
		origin: Vector2,
		artW: number,
		top: number,
		cardTop: number,
		cardH: number,
		typing: boolean
	)
		local key = table.concat({ w, h, origin.X, origin.Y, top, cardTop, cardH, tostring(typing) }, ":")
		if key == last then
			return
		end
		last = key
		root:ClearAllChildren()
		local compact = w < 965 or h < 470
		local sw = math.min(568, w - (if compact then (if w < 580 then 128 else 362) else 26))
		local sh = if compact then 42 else 73
		local sy = if compact then 8 else -14
		local score = box(root, "Score", (w - sw) / 2, sy, sw, sh, Theme.Slate, 8, Theme.PromptEdge)
		score.Visible = not typing
		Screen.dress(score, "plate", { deco = 0, seed = 7 })
		local side = math.floor(sw * 0.38)
		local size = if sw < 340 then 21 elseif compact then 31 else 43
		local pointsW = math.min(if compact then 52 else 72, side * 0.44)
		local labels = {}
		local gap = text(score, "", side, sh * 0.52, sw - side * 2, sh * 0.37, 15, A.cream)
		text(
			score,
			if p.round == p.total then "FINAL" else "ROUND " .. p.round .. "/" .. p.total,
			side,
			sh * 0.12,
			sw - side * 2,
			sh * 0.38,
			17,
			A.gold,
			Theme.Title
		)
		local lane = math.min(w * 0.23, 230)
		local space = math.max(0, cardTop - top - 10)
		local tagH = if compact then 18 else 28
		local center = w / 2
		for i, entry in { me, rival } do
			local mine = i == 1
			local color = if mine then A.cyan else A.pink
			local name = if mine then "YOU" else A.display(entry, me)
			local inset = if sw < 345 then 2 else 12
			A.badge(
				score,
				entry.badge,
				if mine then inset + size / 2 else sw - inset - size / 2,
				sh / 2,
				size
			)
			local nw = side - pointsW - size - inset - 8
			if nw > 24 then
				local label = text(
					score,
					name,
					if mine then inset + size + 4 else sw - side + pointsW + 4,
					0,
					nw,
					sh,
					18,
					color,
					nil,
					if mine then left else right
				)
				A.name(label, if compact then 13 else 17)
			end
			labels[i] = text(
				score,
				"",
				if mine then side - pointsW else sw - side,
				0,
				pointsW,
				sh,
				if compact then 21 else 33,
				color,
				Theme.Mono
			)
			local actor = if mine then localPet else pet
			local bounds = actor.showcaseBounds(false)
			local beside = h < 470 and w >= 580
			local scale = math.max(
				0,
				math.min(
					0.97,
					(space - (if beside then 0 else tagH) - 8) / bounds.Height,
					lane * 1.35 / bounds.Width
				)
			)
			local x = center + (if mine then -lane else lane)
			local diff = (rival.altitude or 0) - (me.altitude or 0)
			local shift = if mine
				then 0
				else math.clamp(diff * 0.08, -math.min(18, space * 0.08), math.min(18, space * 0.08))
			local y = cardTop - (if compact and not beside then 14 else 5) - bounds.Max.Y * scale - shift
			if not mine then
				y = math.min(y, cardTop - 8 - bounds.Max.Y * scale)
			end
			-- With too little room over the question (typing on an upright phone) the climbers would end up behind the HUD.
			local crowded = not beside and space < 84
			if typing or crowded or (not mine and not rival.mascot) then
				scale = 0
			end
			actor.layout(scale, false)
			local px = origin.X + x - artW / 2
			actor.perch(px, 0, origin.Y + y)
			if scale > 0.05 then
				local tagW = math.min(lane * 1.5, if mine then 54 elseif beside then 78 else 112)
				local tag = box(
					root,
					"Nameplate",
					-- Upright, the village sign of the height pole is at the left edge.
					if beside
						then x + (if mine then 35 else -35 - tagW)
						else math.max(if w < 480 then 98 else 0, x - tagW / 2),
					if beside
						then top + space * 0.63 - tagH / 2
						else math.max(top, y + bounds.Min.Y * scale - tagH - 10),
					tagW,
					tagH,
					Theme.Slate,
					5,
					color
				)
				local arrow = if not mine and math.abs(diff) > 220
					then (if diff > 0 then "▲ " else "▼ ")
					else ""
				A.name(text(tag, arrow .. name, 2, 0, tagW - 4, tagH, 14, color), if compact then 11 else 14)
			end
		end
		paintScore = function()
			local d = (me.score or 0) - (rival.score or 0)
			labels[1].Text = tostring(me.score or 0)
			labels[2].Text = if rival.score then tostring(rival.score) else "—"
			gap.Text = if not rival.score
				then "—"
				elseif d == 0 then "Tied"
				elseif d > 0 then "You lead by " .. d
				else "You trail by " .. -d
		end
		paintScore()
		if state.mode == "Reveal" then
			tickReveal = reveal(root, state, w, h, cardTop, cardH)
		end
	end
	return {
		layout = layout,
		clock = pet.clock,
		pet = pet,
		altitude = function(list: any)
			for _, row in list do
				local target = state.roster[row.userId]
				if target then
					target.score = row.score
					target.altitude = row.altitude
				end
			end
			if paintScore then
				paintScore()
			end
		end,
		update = function(dt: number, time: number, center: number, age: number?)
			if tickReveal then
				tickReveal()
			end
			local alpha = 0
			if age and age > 0 and answer and answer.lift > 0 then
				alpha = math.clamp(math.min(age / 0.18, ((answer.ascentSeconds or 1) - age) / 0.38), 0, 1)
			end
			pet.update(0, dt, time, center, nil, age, alpha)
		end,
		destroy = function()
			pet.destroy()
			stage:Destroy()
			root:Destroy()
		end,
	}
end
return Arena
