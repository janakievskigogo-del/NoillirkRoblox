--!strict
-- The Rewards window: PLAYTIME, DAILY and COMMUNITY. It draws the player's record and passes presses on; the server
-- decides (RewardService). Same layout as docs/rewards_preview.

local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Rules = require(Shared.Rewards)
local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)
require(script.Parent.Parent.StallArt)
local Board = require(script.Parent.Board)

export type Host = {
	record: () -> Rules.Record?,
	seconds: () -> number, -- played today
	now: () -> number,
	claim: (string, number?) -> (),
	community: boolean, -- there is a Noillirk group to join; without one the tab says COMING SOON
	like: () -> (),
	-- Each asks Roblox and answers later: true once done.
	member: ((boolean) -> ()) -> (),
	join: ((boolean) -> ()) -> (),
	favourite: ((boolean) -> ()) -> (),
	-- The lobby's feathers again, over the dim, and a way to change their number. nil where the window needs the room.
	wallet: (GuiObject) -> ((number) -> ())?,
	feathers: () -> number,
}
export type Paid = {
	key: string,
	feathers: number?,
	hints: number?,
	skips: number?,
	double: number?,
	pet: string?,
}

type Tab = {
	key: string,
	words: string,
	title: string,
	icon: string,
	face: string,
	color: Color3,
	fill: Color3?, -- of the window's sign
}
local TABS: { Tab } = {
	{
		key = "playtime",
		words = "PLAYTIME",
		title = "PLAYTIME REWARDS",
		icon = "clock",
		face = "cyan",
		color = Color3.fromHex("#5CE1E6"),
	},
	{
		key = "daily",
		words = "DAILY",
		title = "DAILY REWARDS",
		icon = "cal",
		face = "gold",
		color = Color3.fromHex("#FFD24D"),
	},
	{
		key = "community",
		words = "COMMUNITY",
		title = "COMMUNITY REWARD",
		icon = "folk",
		face = "coral",
		color = Color3.new(1, 1, 1),
		fill = Color3.fromHex("#E8357A"),
	},
}
local CREAM, SOFT = Color3.fromHex("#FFF3DC"), Color3.fromHex("#B9C3D6")
local WHITE, GONE = Color3.new(1, 1, 1), Color3.fromHex("#7F8AA3")
local LIME, GREEN = Color3.fromHex("#D8FFB8"), Color3.fromHex("#8DF0A0")
local GOLD, PINK = Color3.fromHex("#FFD24D"), Color3.fromHex("#FF7EAC")
local FLOAT = 1.1 -- s a "+500" stays

local Window = {}
Window.tabs = TABS

local function comma(number: number): string
	return Screen.format(number)
end
-- "2 HINTS", "1 SKIP"
local function several(number: number, word: string): string
	return `{number} {word}{if number == 1 then "" else "S"}`
end
local function named(prize: Rules.Prize): string
	if prize.hints then
		return several(prize.hints, "HINT")
	elseif prize.skips then
		return several(prize.skips, "SKIP")
	end
	return comma(prize.feathers or 0) .. (if prize.egg then " + EGG" else "")
end
local function clock(seconds: number): string
	local left = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", left // 60, left % 60)
end

-- What waits in each tab.
function Window.marks(
	record: Rules.Record?,
	seconds: number,
	now: number,
	community: boolean
): { [string]: number }
	if not record then
		return { playtime = 0, daily = 0, community = 0 }
	end
	local open = 0
	for index in Rules.PLAY do
		if Rules.playReady(record.taken, seconds, index) then
			open += 1
		end
	end
	local _, ready = Rules.gift(record, now)
	return {
		playtime = open,
		daily = if ready then 1 else 0,
		community = if community and not record.group then 1 else 0,
	}
end

type Box = RewardArt.Box
type Prize = {
	key: string,
	state: string, -- "got", "ready" or "wait"
	top: string,
	icon: string,
	count: number,
	low: string,
	cell: number, -- of the picture
	rim: string?,
	ink: Color3?,
	text: number?,
	edge: number?, -- from the box's edge to the middle of its words
	go: (() -> ())?,
}

function Window.open(parent: Instance, host: Host, close: () -> (), first: string?)
	local window = Board.open(parent, "REWARDS", close)
	local shade = window.shade
	local tabs = TABS
	local function marks(): { [string]: number }
		return Window.marks(host.record(), host.seconds(), host.now(), host.community)
	end
	local current = first
	if not current then
		local waiting = marks()
		current = "playtime"
		for _, tab in tabs do
			if waiting[tab.key] > 0 then
				current = tab.key
				break
			end
		end
	end
	local joined, asking, favourite = false, false, false
	if host.community then
		host.member(function(yes)
			joined = joined or yes
		end)
	end

	local tabLayer = Screen.frame(shade, { Name = "Tabs", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local body = Screen.frame(window.content, { Name = "Body", Size = UDim2.fromScale(1, 1) })
	local floats = Screen.frame(shade, { Name = "Floats", Size = UDim2.fromScale(1, 1), ZIndex = 8 })
	local spots: { [string]: Vector2 } = {} -- the middle of each prize, on the board
	local timers: { () -> () } = {}
	local shape, cell, area = "", 2, { x = 0, y = 0, w = 0, h = 0 } :: Box
	local build: () -> ()

	local function pick(key: string)
		if current ~= key then
			current = key
			build()
		end
	end

	-- One reward: what it is on top, a picture, and when.
	local function prize(box: Box, o: Prize)
		local big, got, ready = cell == 3, o.state == "got", o.state == "ready"
		local holder: GuiObject
		if ready and o.go then
			local button = Screen.button(body, "", o.go, {
				Name = o.key,
				Skin = false,
				Outlined = false,
				BackgroundTransparency = 1,
				ZIndex = 2,
			})
			button:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
				button.BackgroundTransparency = 1
			end)
			holder = button
		else
			holder = Screen.frame(body, { Name = o.key, ZIndex = 2 })
		end
		holder.Position, holder.Size = UDim2.fromOffset(box.x, box.y), UDim2.fromOffset(box.w, box.h)
		Screen.dress(holder, "prize", {
			tone = o.state,
			edge = if got then "#2c3850" elseif ready then "#7ecb45" else o.rim or "#3d4d6e",
			cell = cell,
			theme = "forest",
		})
		if ready then
			local light = Screen.frame(holder, {
				Name = "Light",
				BackgroundColor3 = WHITE,
				BackgroundTransparency = 0.88,
				Position = UDim2.fromOffset(2 * cell, 2 * cell),
				Size = UDim2.new(1, -4 * cell, 1, -4 * cell),
				Visible = false,
			})
			for signal, on in
				{
					[holder.MouseEnter] = true,
					[holder.SelectionGained] = true,
					[holder.MouseLeave] = false,
					[holder.SelectionLost] = false,
				} :: { [any]: boolean }
			do
				signal:Connect(function()
					light.Visible = on
				end)
			end
		end
		spots[o.key] = Vector2.new(box.x + box.w / 2, box.y + box.h / 2)
		local ink = if got then GONE elseif ready then WHITE else o.ink or CREAM
		local under = if ready then LIME else SOFT
		local middle = box.h / 2
		if box.h < 60 then
			if got then
				RewardArt.icon(holder, "check", box.w / 2, middle - 1, 3)
				return
			end
			RewardArt.icon(holder, o.icon, 20, middle - 1, 2)
			RewardArt.words(
				holder,
				o.top,
				40,
				box.h * 0.33,
				12.5,
				{ align = "Left", color = ink, max = box.w - 45 }
			)
			local _, write = RewardArt.words(
				holder,
				o.low,
				40,
				box.h * 0.68,
				12,
				{ align = "Left", color = under, max = box.w - 45 }
			)
			timers[o.key] = write :: any
			return
		end
		local k = o.cell
		local places = if o.count == 1
			then { { 0, 0 } }
			elseif o.count == 2 then { { -3.5, 1 }, { 3.5, -1 } }
			else { { -6, 1 }, { 6, 1 }, { 0, -1 } }
		if not got then
			for _, at in places do
				RewardArt.icon(holder, o.icon, box.w / 2 + at[1] * k, middle + at[2] * k, k)
			end
		end
		local edge = o.edge or (if big then 19 else 12)
		RewardArt.words(holder, o.top, box.w / 2, edge, o.text or (if big then 18 else 12.5), {
			color = ink,
			max = box.w - 6 * cell,
		})
		if got then
			RewardArt.icon(holder, "check", box.w / 2, middle, if big then 4 else 3)
		else
			local _, write = RewardArt.words(holder, o.low, box.w / 2, box.h - edge, if big then 16 else 12, {
				color = under,
				max = box.w - 6 * cell,
			})
			timers[o.key] = write :: any
		end
	end

	-- The wide button at the bottom, with a line of words before it when there is one.
	local function foot(x: number, w: number, label: string, face: string, go: (() -> ())?, say: string?)
		local big = cell == 3
		local high = if big then 60 else 44
		local y = area.h - (if big then 96 else 68)
		local wide = if say then (if big then 246 elseif shape == "tall" then 150 else 158) else w
		if say then
			RewardArt.words(body, say, x + (if big then 6 else 2), y + high / 2 - 1, if big then 17 else 12, {
				align = "Left",
				color = SOFT,
				max = w - wide - 12,
			})
		end
		local button, write = RewardArt.button(
			body,
			"Do",
			label,
			face,
			if big then 21 else 14,
			{ x = x + w - wide, y = y, w = wide, h = high },
			function()
				if go then
					go()
				end
			end
		)
		button.Interactable = go ~= nil
		return write
	end

	local function playtime(record: Rules.Record, x: number, y: number, w: number, room: number)
		local big = cell == 3
		local columns = if shape == "tall" then 3 else 4
		local rows, gap = #Rules.PLAY // columns, if big then 9 else 6
		local wide = math.floor((w - gap * (columns - 1)) / columns / cell) * cell
		local high = math.floor((room - (if big then 81 else 56) - gap * (rows - 1)) / rows / cell) * cell
		local seconds, open = host.seconds(), 0
		for index, step in Rules.PLAY do
			local ready = Rules.playReady(record.taken, seconds, index)
			local got = table.find(record.taken, index) ~= nil
			local feathers = step.prize.feathers
			if ready then
				open += 1
			end
			local last = index == #Rules.PLAY
			prize({
				x = x + (index - 1) % columns * (wide + gap),
				y = y + (index - 1) // columns * (high + gap),
				w = wide,
				h = high,
			}, {
				key = "p" .. index,
				state = if got then "got" elseif ready then "ready" else "wait",
				top = named(step.prize),
				icon = if feathers then "feather" elseif step.prize.hints then "bulb" else "skip",
				count = if feathers
					then (if feathers < 700 then 1 elseif feathers < 2000 then 2 else 3)
					else step.prize.hints or 1,
				low = if ready then "CLAIM" else clock(step.at - seconds),
				cell = cell,
				rim = if last then "#d98f24" else nil,
				ink = if last then GOLD else nil,
				go = function()
					host.claim("play", index)
				end,
			})
			if not got and not ready then
				local write: any = timers["p" .. index]
				timers["p" .. index] = function()
					write(clock(step.at - host.seconds()))
				end
			else
				timers["p" .. index] = nil
			end
		end
		foot(
			x,
			w,
			if open > 0 then `CLAIM ALL ({open})` else "KEEP PLAYING",
			if open > 0 then "gold" else "navy",
			if open > 0
				then function()
					host.claim("plays")
				end
				else nil,
			"NEW ONES EVERY DAY"
		)
	end

	local function left(): string
		local seconds = math.floor(Rules.untilTomorrow(host.now()))
		return string.format("NEXT IN %d:%02d:%02d", seconds // 3600, seconds // 60 % 60, seconds % 60)
	end
	local function daily(record: Rules.Record, x: number, y: number, w: number, room: number)
		local big, tall = cell == 3, shape == "tall"
		local gap = if big then 9 else 6
		local rows = if tall then 3 else 2
		local wide = if tall
			then math.floor((w - gap * 2) / 3 / cell) * cell
			else math.floor((w - gap * 3) / 4 / cell) * cell
		local high = math.floor((room - (if big then 81 else 56) - gap * (rows - 1)) / rows / cell) * cell
		local day, ready, done = Rules.gift(record, host.now())
		for index, gift in Rules.DAYS do
			local last = index == #Rules.DAYS
			local box: Box = {
				x = x + (index - 1) % 3 * (wide + gap),
				y = y + (index - 1) // 3 * (high + gap),
				w = wide,
				h = high,
			}
			if last then
				box = if tall
					then { x = x, y = y + 2 * (high + gap), w = 3 * wide + 2 * gap, h = high }
					else { x = x + 3 * (wide + gap), y = y, w = wide, h = 2 * high + gap }
			end
			local feathers = gift.feathers or 0
			prize(box, {
				key = "d" .. index,
				state = if index <= done then "got" elseif ready and index == day then "ready" else "wait",
				top = "DAY " .. index,
				icon = if gift.egg
					then "egg"
					elseif gift.hints then "bulb"
					elseif gift.skips then "skip"
					else "feather",
				count = if gift.egg
						or gift.hints
						or gift.skips
						or feathers < 2000
					then 1
					elseif feathers < 5000 then 2
					else 3,
				low = named(gift),
				cell = if last then (if big then 8 else 5) elseif big then 4 else 3,
				rim = if last then "#c78bff" else nil,
				ink = if last then Color3.fromHex("#E2C2FF") else nil,
				text = if last then (if big then 22 else 14) else nil,
				edge = if last then (if big then 30 else 15) else nil,
				go = function()
					host.claim("day")
				end,
			})
			timers["d" .. index] = nil
		end
		local write = foot(
			x,
			w,
			if ready then `CLAIM DAY {day}` else left(),
			if ready then "gold" else "navy",
			if ready
				then function()
					host.claim("day")
				end
				else nil
		)
		if not ready then
			timers.next = function()
				write(left(), "navy")
			end
		end
	end

	-- The gold card: what the community gift holds.
	local function giftCard(box: Box, got: boolean)
		local big, tall = cell == 3, shape == "tall"
		local gold = if big then 20 else 12 -- cells
		local card = Screen.frame(body, {
			Name = "Gift",
			Position = UDim2.fromOffset(box.x, box.y),
			Size = UDim2.fromOffset(box.w, box.h),
			ZIndex = 2,
		})
		Screen.dress(card, "gift", { cell = cell, theme = "forest", foot = gold })
		spots.group = Vector2.new(box.x + box.w / 2, box.y + box.h * 0.4)
		local middle, most = box.w / 2, box.w - 14 * cell
		local thick = if big then 3 else 2
		local top, bottom = 5 * cell, box.h - (5 + gold) * cell -- of the dark window
		RewardArt.words(
			card,
			if got then "Thank you!" else "Huge Boost!",
			middle,
			box.h - (3 + gold / 2) * cell,
			if big then 31 else 17,
			{ color = WHITE, line = thick, max = box.w - 6 * cell }
		)
		if got then
			RewardArt.icon(card, "check", middle, (top + bottom) / 2 - cell, if big then 10 else 6)
			return
		end
		RewardArt.words(card, "FREE GIFT", middle, top + (if big then 24 else 13), if big then 23 else 13.5, {
			color = GOLD,
			max = most,
		})
		local gift = Rules.GROUP
		-- One half of the window: a picture, its tag, and what it is under it.
		local function half(x: number, y: number, icon: string, size: number, lines: { { any } })
			RewardArt.icon(card, icon, x, y, size)
			local at = y + (if big then 60 else 34)
			for _, entry in lines do
				RewardArt.words(card, entry[1], x, at, entry[3], {
					color = entry[2],
					max = if tall then box.w / 2 - 6 * cell else most,
				})
				at += if big then 23 else 14
			end
		end
		local double = {
			{ `FOR {(gift.double or 0) // 60} MINUTES`, GOLD, if big then 19 else 12 },
		}
		local hints = {
			{ several(gift.hints or 0, "HINT"), Color3.fromHex("#8FF1F4"), if big then 21 else 12.5 },
		}
		local function tag(x: number, y: number)
			RewardArt.words(card, "2X", x, y, if big then 34 else 19, { color = LIME, line = thick, z = 5 })
		end
		if tall then
			local y = (top + bottom) / 2 - 2
			half(box.w * 0.28, y, "feather", 4, double)
			tag(box.w * 0.28 + 24, y + 15)
			half(box.w * 0.74, y, "bulb", 4, hints)
			return
		end
		local from, room = top + (if big then 42 else 24), bottom - top - (if big then 42 else 24)
		local y = from + room * 0.2
		half(middle, y, "feather", if big then 6 else 4, double)
		tag(middle + (if big then 40 else 26), y + (if big then 24 else 14))
		half(middle, from + room * 0.71, "bulb", if big then 5 else 3, hints)
	end

	local function community(record: Rules.Record, x: number, y: number, w: number, room: number)
		local big, tall = cell == 3, shape == "tall"
		local gap = if big then 18 else 8
		local wide = if tall then w else math.round(w * 0.4 / cell) * cell
		local high = if tall then 162 else math.floor((room - 6) / cell) * cell
		local got = record.group
		giftCard({ x = x, y = y, w = wide, h = high }, got)

		-- What to do for it.
		local rx = if tall then x else x + wide + gap
		local rw = if tall then w else w - wide - gap
		local ry = if tall then y + high + 8 else y
		local space = if tall then room - 6 - high - 8 else high
		local head, rowHigh = if big then 33 else 17, if big then 75 else 46
		local green, between = if big then 66 else 44, if big then 9 else 4
		local claimHigh = if big then 78 else 46
		local spare = math.max(0, space - 2 * head - rowHigh - 2 * green - between - claimHigh)
		local pause = math.min(math.floor(spare / 2), if big then 30 elseif tall then 24 else 16)
		local text = if big then 19 elseif tall then 14 else 12.5

		local function heading(words: string)
			RewardArt.words(
				body,
				words,
				rx + rw / 2,
				ry + head / 2 - (if big then 3 else 1),
				if big then 24 else 14.5,
				{
					color = CREAM,
					max = rw,
				}
			)
			ry += head
		end
		heading("Requirement:")
		local row = Screen.panel(body, {
			Name = "JoinRow",
			Position = UDim2.fromOffset(rx, ry),
			Size = UDim2.fromOffset(rw, rowHigh),
			Skin = "well",
			SkinOptions = {},
			ZIndex = 2,
		})
		local buttonWide = if big then 102 else 70
		local from = if big then 69 else 40
		local lead, name = "JOIN THE ", "GROUP!"
		local most = rw - buttonWide - from - (if big then 18 else 10)
		local size = math.min(text, text * most / (RewardArt.width(lead .. name, text) + 4))
		RewardArt.icon(row, "folk", if big then 39 else 21, rowHigh / 2 - cell / 2, cell)
		RewardArt.words(row, lead, from, rowHigh / 2 - 1, size, { align = "Left", color = CREAM })
		RewardArt.words(row, name, from + RewardArt.width(lead, size), rowHigh / 2 - 1, size, {
			align = "Left",
			color = PINK,
		})
		if joined or got then
			RewardArt.icon(row, "check", rw - (if big then 51 else 34), rowHigh / 2 - cell / 2, cell)
		else
			-- On phones the button is drawn inside its row's frame; the whole end of the row takes the tap.
			local tallButton = if big then 51 else rowHigh - 12
			local function go()
				if host.community and not asking then
					asking = true
					host.join(function(yes)
						asking, joined = false, joined or yes
					end)
				end
			end
			local press = RewardArt.button(
				row,
				"Join",
				if host.community then "JOIN" else "SOON",
				if host.community then "coral" else "navy",
				if big then 18 else 12.5,
				{
					x = rw - buttonWide - (if big then 12 else 6),
					y = (rowHigh - tallButton) / 2,
					w = buttonWide,
					h = tallButton,
				},
				go
			)
			press.Interactable = host.community
			if not big then
				local least = press:FindFirstChildOfClass("UISizeConstraint")
				if least then
					least:Destroy()
				end
				Ui.make("TextButton", {
					Name = "Reach",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(buttonWide + 4, 46),
					BackgroundTransparency = 1,
					Text = "",
					AutoButtonColor = false,
					Selectable = false,
					Interactable = host.community,
					ZIndex = 5,
					Parent = press,
				}).Activated
					:Connect(function()
						Sounds.play("ui_click")
						go()
					end)
			end
		end
		ry += rowHigh + pause

		-- Neither of these changes the gift: Roblox does not allow paying for them.
		heading("Please also:")
		-- hinted: pressing it really does it. LIKE only says where: Roblox has no way to like a game from inside it.
		local function ask(
			key: string,
			icon: string,
			words: string,
			done: boolean,
			hinted: boolean,
			go: () -> ()
		)
			local button = RewardArt.button(
				body,
				key,
				"",
				if done then "navy" else "green",
				text,
				{ x = rx, y = ry, w = rw, h = green },
				go
			)
			button.Interactable = not done
			local middle = green / 2 - cell - cell // 2
			if big and hinted and not done then
				middle -= 2 -- room for the hint under it
			end
			RewardArt.icon(button, icon, (if big then 39 else 21) - cell, middle, cell)
			RewardArt.words(button, words, from - cell, middle, text, {
				align = "Left",
				color = if done then SOFT else WHITE,
				line = if big then 2 else 1.5,
				max = rw - from - (if done then (if big then 72 else 46) else 5 * cell),
			})
			if done then
				RewardArt.icon(button, "check", rw - (if big then 42 else 28), middle, cell)
			elseif hinted then
				-- Small in the corner: this whole bar is a button.
				local hint = RewardArt.words(
					button,
					"Click on me!",
					rw - (if big then 18 else 10),
					green - (if big then 16 else 13),
					if big then 13 else 10,
					{ name = "Hint", align = "Right", color = WHITE, line = if big then 2 else 1.5, z = 4 }
				)
				hint.FontFace =
					Font.new(hint.FontFace.Family, Enum.FontWeight.ExtraBold, Enum.FontStyle.Italic)
			end
			ry += green + between
		end
		ask("Like", "thumb", "LIKE THE GAME!", false, false, host.like)
		ask("Favorite", "star", "FAVORITE THE GAME!", favourite, true, function()
			host.favourite(function(yes)
				favourite = favourite or yes
			end)
		end)

		local can = joined and not got and host.community
		local take = RewardArt.button(
			body,
			"Do",
			if got
				then "CLAIMED"
				elseif not host.community then "COMING SOON"
				elseif joined then "CLAIM"
				else "JOIN THE GROUP TO CLAIM",
			if can then "green" else "navy",
			if can then (if big then 32 else 19) elseif big then 20 else 13,
			{ x = rx, y = (if tall then y + room - 6 else y + high) - claimHigh, w = rw, h = claimHigh },
			function()
				host.claim("group")
			end
		)
		take.Interactable = can
	end

	-- The tabs: a column beside the board, or a row at its top on an upright screen.
	local function drawTabs(place: (number) -> Box)
		tabLayer:ClearAllChildren()
		local big, waiting = cell == 3, marks()
		for i, tab in tabs do
			local box = place(i)
			local on = tab.key == current
			local face = RewardArt.faces[if on then tab.face else "navy"]
			local button = Screen.button(tabLayer, "", function()
				pick(tab.key)
			end, { Name = tab.words, BackgroundColor3 = face[1], Cue = "ui_tab_switch" })
			RewardArt.seat(button, box)
			local long = #tab.words > 8
			-- Positions count from the button's face, which starts one cell in.
			if big then
				RewardArt.icon(button, tab.icon, 33 - cell, box.h / 2 - 3 - cell, 3)
				RewardArt.words(
					button,
					tab.words,
					60 - cell,
					box.h / 2 - 1.5 - cell,
					if long then 16 else 18,
					{
						align = "Left",
						color = face[2],
						max = box.w - 60 - 4 * cell,
					}
				)
			else
				RewardArt.icon(button, tab.icon, box.w / 2 - cell, 18 - cell, 2)
				RewardArt.words(
					button,
					tab.words,
					box.w / 2 - cell,
					box.h - 13 - cell,
					if long then 11.5 else 12,
					{
						color = face[2],
						max = box.w - 4 * cell,
					}
				)
			end
			local count = waiting[tab.key]
			if count > 0 then
				local dot = Screen.frame(button, {
					Name = "Waiting",
					-- Upright, the last tab sits right under the red X: the mark stays inside the tab.
					Position = UDim2.fromOffset(
						box.w - (if big then 18 elseif shape == "tall" then 22 else 12) - cell,
						(if big then -9 elseif shape == "tall" then 1 else -6) - cell
					),
					Size = UDim2.fromOffset(9 * cell, 9 * cell),
					ZIndex = 6,
				})
				Screen.dress(dot, "dot", { cell = cell, theme = "forest" })
				RewardArt.words(
					dot,
					if tab.key == "playtime" then tostring(count) else "!",
					4.5 * cell,
					4.5 * cell - 0.5,
					if big then 17 else 11.5,
					{ color = WHITE }
				)
			end
		end
	end

	-- Everything the picture depends on, except the running clocks.
	local function sketch(): string
		local record = host.record()
		if not record then
			return "none"
		end
		local waiting = marks()
		local day, ready, done = Rules.gift(record, host.now())
		return table.concat({
			current :: string,
			waiting.playtime,
			waiting.community,
			tostring(record.group),
			table.concat(record.taken, ","),
			day,
			tostring(ready),
			done,
			tostring(joined),
			tostring(favourite),
		}, " ")
	end

	local drawn = ""
	build = function()
		local size = shade.AbsoluteSize
		local record = host.record()
		if size.X < 100 or size.Y < 100 or not record then
			return
		end
		drawn = sketch()
		shape, cell = Board.shape(size), math.max(1, Screen.cell())
		local big, tall = shape == "big", shape == "tall"
		local tabBox: Box
		-- The column of tabs stands beside the middle of the board.
		local function beside(box: Box, high: number, gap: number): number
			return math.round(box.y + (box.h - #tabs * high - (#tabs - 1) * gap) / 2)
		end
		if big then
			local h = math.min(519, size.Y - 39)
			local x = math.round((size.X - 876) / 2)
			area = { x = x + 183, y = Board.middle(shade, shape, h), w = 693, h = h }
			tabBox = { x = x, y = beside(area, 66, 14), w = 168, h = 66 }
		elseif tall then
			local w = math.min(size.X - 13, 500)
			local top = math.min(34, math.max(Board.top(shape), size.Y - 557))
			local h = math.min(size.Y - top - 5, 640)
			if size.Y >= Board.TABLET then
				top = Board.middle(shade, shape, h)
			end
			area = { x = math.round((size.X - w) / 2), y = top, w = w, h = h }
			tabBox = area
		else
			local middle, free = Screen.clear(size, 542)
			local w = math.clamp(free - 104, 380, 520)
			middle = (Screen.clear(size, w + 92))
			local h = math.min(size.Y - 25, 330)
			area = { x = math.round(middle - (w + 92) / 2) + 92, y = 20, w = w, h = h }
			tabBox = { x = area.x - 92, y = beside(area, 54, 8), w = 86, h = 54 }
		end
		window.place(area)

		-- A gamepad keeps its place.
		local selected = GuiService.SelectedObject
		local name = if selected
				and (selected:IsDescendantOf(body) or selected:IsDescendantOf(tabLayer))
			then selected.Name
			else nil
		body:ClearAllChildren()
		table.clear(timers)
		table.clear(spots)

		local side = if big then 45 else 28
		local inner = area.w - 2 * side
		local y = if big then 54 else 30
		if tall then
			local wide = math.floor((inner - 6 * (#tabs - 1)) / #tabs)
			drawTabs(function(i)
				return { x = area.x + side + (i - 1) * (wide + 6), y = area.y + y + 4, w = wide, h = 54 }
			end)
			y += 72
		else
			drawTabs(function(i)
				return {
					x = tabBox.x,
					y = tabBox.y + (i - 1) * (tabBox.h + (if big then 14 else 8)),
					w = tabBox.w,
					h = tabBox.h,
				}
			end)
		end
		local room = area.h - (if big then 33 else 22) - y
		for _, tab in tabs do
			if tab.key == current then
				window.title(tab.title, tab.color, tab.fill)
			end
		end
		if current == "playtime" then
			playtime(record, side, y, inner, room)
		elseif current == "daily" then
			daily(record, side, y, inner, room)
		else
			community(record, side, y, inner, room)
		end
		if name then
			local again = body:FindFirstChild(name, true) or tabLayer:FindFirstChild(name)
			if not again or not again:IsA("TextButton") or not again.Interactable then
				again = tabLayer:FindFirstChildWhichIsA("TextButton")
			end
			GuiService.SelectedObject = again :: any
		end
	end

	-- The wallet over the dim counts up to what was just paid.
	local shown = host.feathers()
	local write = if Screen.cell() == 3 then host.wallet(shade) else nil

	type Float = { label: TextLabel, x: number, y: number, age: number }
	local flying: { Float } = {}
	local second = 0
	local blips, blipAt = 0, 0
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		build()
	end)
	build()
	if GuiService.SelectedObject then
		GuiService.SelectedObject = (
			body:FindFirstChild("Do") or tabLayer:FindFirstChildWhichIsA("TextButton")
		) :: any
	end

	return {
		shade = shade,
		-- The record changed.
		refresh = function()
			if sketch() ~= drawn then
				build()
			end
		end,
		-- What the server just paid floats up from where it was taken.
		paid = function(list: { Paid })
			local big = cell == 3
			for _, entry in list do
				local at = if entry.key == "day" then nil else spots[entry.key]
				if entry.key == "day" then
					local record = host.record()
					local _, _, done = Rules.gift(record :: Rules.Record, host.now())
					at = spots["d" .. done]
				end
				if at then
					local words = {}
					if entry.feathers then
						table.insert(words, "+" .. comma(entry.feathers))
					end
					if entry.double then
						table.insert(words, "2X FEATHERS!")
					end
					if entry.hints then
						table.insert(words, "+" .. several(entry.hints, "HINT"))
					end
					if entry.skips then
						table.insert(words, "+" .. several(entry.skips, "SKIP"))
					end
					local x, y = area.x + at.X, area.y + at.Y
					local label =
						RewardArt.words(floats, table.concat(words, "  "), x, y, if big then 26 else 16, {
							color = GREEN,
							line = if big then 3 else 2,
						})
					table.insert(flying, { label = label, x = x, y = y, age = 0 })
				end
			end
		end,
		step = function(dt: number)
			for i = #flying, 1, -1 do
				local float = flying[i]
				float.age += dt
				local q = float.age / FLOAT
				if q >= 1 then
					float.label:Destroy()
					table.remove(flying, i)
				else
					local rise = if Screen.reduceMotion then 0 else q * (if cell == 3 then 42 else 24)
					float.label.Position = UDim2.fromOffset(math.round(float.x), math.round(float.y - rise))
					local clear = if q < 0.6 then 0 else (q - 0.6) / 0.4
					float.label.TextTransparency = clear
					local stroke = float.label:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Transparency = clear
					end
				end
			end
			local feathers = host.feathers()
			if write and shown ~= feathers then
				if shown < feathers and blips < 8 and os.clock() >= blipAt then
					blips, blipAt = blips + 1, os.clock() + 0.07
					Sounds.play("points_count_blip")
				end
				shown += (feathers - shown) * math.min(1, dt * 9)
				if math.abs(feathers - shown) < 4 or Screen.reduceMotion then
					if shown < feathers and blips > 0 then
						Sounds.play("tally_done")
					end
					shown = feathers
				end
				write(math.round(shown))
			else
				blips = 0
			end
			second += dt
			if second >= 0.25 then
				second = 0
				if sketch() ~= drawn then
					build()
				else
					for _, run in timers do
						run()
					end
				end
			end
		end,
	}
end

return Window
