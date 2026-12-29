--!strict
-- The TOP 100 window: four boards, the best three on a podium with their own pets, the rest in a list, and where you
-- stand. It only draws what TopService sends. Same layout as docs/leaders_preview.

local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Tops = require(Shared.Tops)
local Client = script.Parent.Parent
local Crown = require(Client.Crown)
local LeaderArt = require(Client.LeaderArt)
local RewardArt = require(Client.RewardArt)
local Screen = require(Client.Screen)
local StallArt = require(Client.StallArt)
local Ui = require(Client.Ui)
local buildMascot = require(Client.Mascots)
local Board = require(script.Parent.Board)

type Box = RewardArt.Box
export type Host = {
	userId: number,
	pet: () -> string,
	season: () -> number, -- s left of it
	ask: (string) -> (),
	-- The boards as they came last; Leaders.read fills it.
	boards: { [string]: Shown },
}
export type Shown = { rows: { [string]: { Tops.Row } }, mine: { [string]: number } }

local CREAM, GOLD = Color3.fromHex("#FFF3DC"), Color3.fromHex("#FFD24D")
local SOFT, FAINT = Color3.fromHex("#B9C3D6"), Color3.fromHex("#8F9BB2")
local PERIODS = { { "season", "THIS SEASON" }, { "all", "ALL TIME" } }
local PLACES = { 0, -1, 1 } -- the first stands in the middle, the second on its left
-- What the line under YOU can do without on a narrow phone.
local SPARE =
	{ { " MORE FOR ", " TO " }, { " MORE TO ", " TO " }, { " TO GET ON$", "" }, { " TO TAKE #1$", "" } }

local Leaders = {}

-- One board as the server sends it.
function Leaders.read(message: any): Shown
	local shown: Shown = { rows = {}, mine = {} }
	for _, period in Tops.PERIODS do
		local list, rows = message[period], {}
		for i, id in list.ids do
			rows[i] = { userId = id, name = list.names[i], value = list.values[i], pet = list.pets[i] }
		end
		shown.rows[period], shown.mine[period] = rows, message.mine[period]
	end
	return shown
end

function Leaders.open(parent: Instance, host: Host, close: () -> (), first: string?)
	local window = Board.open(parent, "TOP 100", close)
	local shade = window.shade
	local current, period = first or "rank", "season"
	local tabLayer = Screen.frame(shade, { Name = "Tabs", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local body = Screen.frame(window.content, { Name = "Body", Size = UDim2.fromScale(1, 1) })
	local shape, cell, area = "", 2, { x = 0, y = 0, w = 0, h = 0 } :: Box
	local build: () -> ()
	local moving: { (number, number) -> () } = {} -- what moves on the podium: (dt, clock)
	local clock, second = 0, 0
	local scrolled: { [string]: number } = {}

	local function pick(board: string, span: string)
		if current ~= board or period ~= span then
			current, period = board, span
			build()
		end
	end

	local function podium(board: any, box: Box, rows: { Tops.Row }?)
		local big, tall = cell == 3, shape == "tall"
		local w, h = box.w // cell, box.h // cell
		local wide = (w - 8) // 3 -- one pedestal
		local heights = if big then { 70, 60, 52 } elseif tall then { 55, 48, 44 } else { 59, 52, 47 }
		local frame = Screen.frame(body, {
			Name = "Podium",
			Position = UDim2.fromOffset(box.x, box.y),
			Size = UDim2.fromOffset(w * cell, h * cell),
			ClipsDescendants = true,
			ZIndex = 2,
		})
		local light = h - 3 - heights[1] - (if big then 24 else 18)
		LeaderArt.put(frame, "leadersky", 0, 0, w, h, cell, { picture = board.key, thick = light }, 1)
		LeaderArt.light(frame, board.key, w, h, light, cell, 2)

		-- Nine stars that glint in turn.
		for i = 0, 8 do
			local x, y = (i * 61 + 17) % (w - 8) + 4, (i * 37 + 9) % math.round(h * 0.45) + 4
			local star = Screen.frame(frame, {
				Name = "Star",
				Position = UDim2.fromOffset(x * cell, y * cell),
				Size = UDim2.fromOffset(cell, cell),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
			})
			local arms = {}
			for j, arm in { { -1, 0, 3, 1 }, { 0, -1, 1, 3 } } do
				arms[j] = Screen.frame(star, {
					Position = UDim2.fromOffset(arm[1] * cell, arm[2] * cell),
					Size = UDim2.fromOffset(arm[3] * cell, arm[4] * cell),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 0.1,
					Visible = false,
				})
			end
			table.insert(moving, function(_, now)
				local z = math.sin(now * 1.3 + i * 1.9)
				star.BackgroundTransparency = if z < 0.35 then 1 else 1 - (z - 0.35) * 1.5
				arms[1].Visible, arms[2].Visible = z > 0.8, z > 0.8
			end)
		end

		local base = h - 3
		LeaderArt.put(
			frame,
			"leadercloud",
			0,
			(base - (if big then 22 else 19)) * cell,
			w,
			24,
			cell,
			{ picture = board.key, thick = if big then 17 else 12, seed = 5 },
			5
		)
		for place = 3, 1, -1 do
			local row = rows and rows[place]
			local x = math.round(w / 2) + PLACES[place] * wide -- its middle, in cells
			local high, own = heights[place], if place == 1 then wide else wide - 1
			local group = Screen.frame(frame, {
				Name = "Place" .. place,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 9 - place,
			})
			local left, top = (x - math.round(wide / 2)) * cell, (base - high) * cell
			LeaderArt.put(group, "pedestal", left, top, own, high + 3, cell, { rank = place }, 1)

			-- The plaque: who, and how much.
			local ph, pw = if big then 17 else 15, if big then own - 8 else own - 6
			local px = left + (if big then 4 else 3) * cell
			local py = top + (if place == 1 then (if big then 29 else 27) elseif big then 25 else 24) * cell
			LeaderArt.put(group, "plaque", px, py, pw, ph, cell, { rank = place }, 2)
			local middle, tallPx = px + pw * cell / 2, ph * cell
			if row then
				local size = if big then 15 else 12
				RewardArt.words(
					group,
					LeaderArt.clip(row.name, size, pw * cell - (if big then 10 else 6)),
					middle,
					py + tallPx * (if big then 0.27 else 0.3),
					size,
					{ color = if row.userId == host.userId then GOLD else CREAM }
				)
				local words, letters = Tops.say(board.key, row.value), if big then 16 else 12.5
				if RewardArt.width(words, letters) + (if big then 36 else 20) > pw * cell then
					words = Tops.brief(board.key, row.value)
				end
				LeaderArt.amount(
					group,
					board,
					words,
					middle,
					py + tallPx * (if big then 0.67 else 0.71),
					letters,
					if big then 2 else 1,
					board.color
				)
			elseif rows then
				RewardArt.words(group, "OPEN", middle, py + tallPx / 2 - 1, if big then 16 else 12.5, {
					color = FAINT,
				})
			end

			-- The pet, with its paws on the stone and the crown on the first one.
			local room = base - high - (if big then 17 else 15)
			local most = Vector2.new(
				(if place == 1 then 1.3 else 1) * wide * cell,
				math.min(
					room,
					if place == 1
						then (if big then 62 elseif tall then 38 else 42)
						else (if big then 40 elseif tall then 27 else 28)
				) * cell
			)
			local foot = top + math.round(1.5 * cell)
			if row then
				Screen.frame(group, {
					Name = "Shadow",
					Position = UDim2.fromOffset(math.round(x * cell - wide * cell * 0.3), top + cell),
					Size = UDim2.fromOffset(math.round(wide * cell * 0.6), cell),
					BackgroundColor3 = Color3.fromHex("#1A0A00"),
					BackgroundTransparency = 0.72,
					ZIndex = 3,
				})
				local stand = Screen.frame(group, { Name = "Pet", Size = UDim2.fromOffset(1, 1), ZIndex = 4 })
				local zoom: UIScale = Ui.make("UIScale", { Parent = stand })
				local model, animate = buildMascot(stand, row.pet)
				local mark = Crown.anchor(model, row.pet) -- before its pose moves it
				animate(0, "idle")
				local bounds = Crown.bounds(model)
				local head = bounds.Min.Y
				if place == 1 then
					local spot = Crown.spots[row.pet]
					Crown.wear(mark, board.key)
					if spot then
						head = math.min(head, spot[2] - 8 * spot[3])
					end
				end
				local scale = math.min(most.X / bounds.Width, most.Y / (bounds.Max.Y - head))
				zoom.Scale = scale
				stand.Position = UDim2.fromOffset(
					math.round(x * cell - (bounds.Min.X + bounds.Max.X) / 2 * scale),
					math.round(foot - bounds.Max.Y * scale)
				)
				-- Thirty steps a second is enough, and the three take turns: some pets are heavy to move.
				local due = place / 90
				table.insert(moving, function(dt)
					due += dt
					if due >= 1 / 30 then
						animate(due, "idle")
						due = 0
					end
				end)
			elseif rows and place == 1 then
				-- Nobody has it yet: the crown waits on the stone.
				Crown.draw(group, board.key, x * cell, top + cell, math.max(2, wide * cell * 0.5 // 13)).ZIndex =
					4
			end
		end
		LeaderArt.put(
			frame,
			"leadercloud",
			0,
			(h - 15) * cell,
			w,
			14,
			cell,
			{ picture = board.key, thick = if big then 9 else 6, seed = 9 },
			10
		)

		if period == "season" then
			local size, high = if big then 15 else 12, if big then 10 else 11
			local function say(): string
				return "ENDS IN " .. Tops.left(host.season())
			end
			local words = say()
			local width = math.round((RewardArt.width(words, size) + (if big then 26 else 16)) / cell)
			local x = if tall then 4 else math.round((w - width) / 2)
			local y = if big then 5 else 4
			LeaderArt.put(frame, "leadersign", x * cell, y * cell, width, high, cell, nil, 11)
			local _, write = RewardArt.words(
				frame,
				words,
				(x + width / 2) * cell,
				(y + high / 2) * cell - 1,
				size,
				{ color = CREAM, z = 12, max = (width - 4) * cell }
			)
			table.insert(moving, function()
				if second == 0 then
					write(say())
				end
			end)
		end
		LeaderArt.put(frame, "leaderrim", 0, 0, w, h, cell, { picture = board.key }, 13)
	end

	local function person(
		board: any,
		list: Instance,
		row: Tops.Row,
		place: number,
		w: number,
		h: number,
		y: number
	)
		local big, you = cell == 3, row.userId == host.userId
		local plate = LeaderArt.put(list, "leaderrow", 0, y, w // cell, h // cell, cell, {
			edge = if you then "#d98f24" else "#2c3a58",
			tone = if you then "#3a2f1c" else "#1a2540",
		})
		plate.Name = "Row" .. place
		local top = Screen.frame(plate, { Name = "Top", Size = UDim2.fromScale(1, 1), ZIndex = 50 })
		local middle, size = h / 2 - (if big then 1 else 0.5), if big then 16 else 12.5
		RewardArt.words(top, "#" .. place, if big then 30 else 19, middle, if big then 16 else 12, {
			color = if you then GOLD else SOFT,
			max = if big then 44 else 30,
		})
		StallArt.pet(top, row.pet, if big then 74 else 50, math.round(middle), 2)
		local right, from = w - (if big then 14 else 9), if big then 98 else 70
		local taken = LeaderArt.amount(
			top,
			board,
			Tops.say(board.key, row.value),
			right,
			middle,
			size,
			if big then 2 else 1,
			CREAM,
			true
		)
		RewardArt.words(top, LeaderArt.clip(row.name, size, right - taken - from - 6), from, middle, size, {
			align = "Left",
			color = if you then GOLD else CREAM,
		})
		return plate
	end

	local function listing(board: any, box: Box, rows: { Tops.Row }?, mine: number)
		local big = cell == 3
		local gap, high = cell * 2, if big then 48 else 44
		local half = (box.w - gap) // 2 // cell * cell
		for i, entry in PERIODS do
			local on = period == entry[1]
			RewardArt.button(
				body,
				entry[1],
				entry[2],
				if on then board.face else "navy",
				if big then 16 else 12,
				{ x = box.x + (i - 1) * (half + gap), y = box.y, w = half, h = high },
				function()
					pick(current, entry[1])
				end
			)
		end
		local place, line = Tops.next(board.key, rows or {}, host.userId, mine)
		-- Nobody is told that they have bought nothing.
		local you = rows ~= nil and (board.key ~= "robux" or place ~= nil)
		local youHigh = if not you then 0 elseif big then 75 else 50
		local top = box.y + high + cell * 3
		local room = box.y + box.h - top - (if you then youHigh + cell * 3 else 0)
		if rows and #rows > 3 then
			local rowHigh, step = if big then 48 else 36, if big then 54 else 40
			local bar = if big then 9 else 6
			local id = current .. period
			local list: ScrollingFrame = Ui.make("ScrollingFrame", {
				Name = "List",
				Position = UDim2.fromOffset(box.x, top),
				Size = UDim2.fromOffset(box.w, room),
				CanvasSize = UDim2.fromOffset(0, math.max(0, (#rows - 3) * step - (step - rowHigh))),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ElasticBehavior = Enum.ElasticBehavior.Never,
				-- Roblox's own bar takes the drag; the one below is what shows.
				ScrollBarThickness = bar,
				ScrollBarImageTransparency = 1,
				ZIndex = 2,
				Parent = body,
			})
			local track = Screen.frame(body, {
				Name = "Track",
				Position = UDim2.fromOffset(box.x + box.w - bar, top),
				Size = UDim2.fromOffset(bar, room),
				BackgroundColor3 = Color3.fromHex("#0B1120"),
				BackgroundTransparency = 0,
				Visible = list.CanvasSize.Y.Offset > room,
				ZIndex = 1,
			})
			local thumb = Screen.frame(track, {
				Name = "Thumb",
				Size = UDim2.fromOffset(
					bar - 2 * (cell - 1),
					math.max(24, math.round(room * room / math.max(1, list.CanvasSize.Y.Offset)))
				),
				BackgroundColor3 = Color3.fromHex("#4D608C"),
				BackgroundTransparency = 0,
			})
			-- Only the rows in sight exist.
			local there: { [number]: Frame } = {}
			local function show()
				local from = list.CanvasPosition.Y
				scrolled[id] = from
				local most = math.max(1, list.CanvasSize.Y.Offset - room)
				thumb.Position = UDim2.fromOffset(
					cell - 1,
					math.round((room - thumb.Size.Y.Offset) * math.clamp(from / most, 0, 1))
				)
				local a, b = math.max(4, 4 + from // step), math.min(#rows, 4 + (from + room) // step)
				for i, plate in there do
					if i < a or i > b then
						plate:Destroy()
						there[i] = nil
					end
				end
				for i = a, b do
					if not there[i] then
						there[i] = person(
							board,
							list,
							rows[i],
							i,
							(box.w - bar - cell) // cell * cell,
							rowHigh,
							(i - 4) * step
						)
					end
				end
			end
			list.CanvasPosition = Vector2.new(0, scrolled[id] or 0)
			list:GetPropertyChangedSignal("CanvasPosition"):Connect(show)
			show()
		else
			LeaderArt.put(
				body,
				"leaderrow",
				box.x,
				top,
				box.w // cell,
				room // cell,
				cell,
				{ edge = "#2c3a58", tone = "#141e31" },
				2
			)
			local x, y = box.x + box.w / 2, top + room / 2
			if rows and #rows > 0 then
				RewardArt.words(body, `PLACE #{#rows + 1} IS OPEN`, x, y, if big then 18 else 12.5, {
					color = board.color,
				})
			elseif rows then
				RewardArt.words(body, "NOBODY YET", x, y - (if big then 14 else 9), if big then 21 else 14)
				RewardArt.words(
					body,
					"BE THE FIRST ONE",
					x,
					y + (if big then 16 else 10),
					if big then 16 else 12,
					{
						color = board.color,
					}
				)
			else
				RewardArt.words(body, "LOADING", x, y, if big then 18 else 13, { color = FAINT })
			end
		end
		if not you then
			return
		end

		-- You, always in sight.
		local y = box.y + box.h - youHigh
		local plate = LeaderArt.put(
			body,
			"leaderrow",
			box.x,
			y,
			box.w // cell,
			youHigh // cell,
			cell,
			{ edge = "#ffc93f", tone = "#2b2a35" },
			2
		)
		plate.Name = "You"
		local face = Screen.frame(plate, { Name = "Top", Size = UDim2.fromScale(1, 1), ZIndex = 50 })
		local number = if place then "#" .. place elseif rows and #rows >= Tops.SIZE then "100+" else ""
		local one, two = youHigh * (if big then 0.33 else 0.31), youHigh * (if big then 0.69 else 0.7)
		local size, from = if big then 18 else 13, if big then 122 else 40
		local right = box.w - (if big then 17 else 11)
		if big then
			RewardArt.words(
				face,
				number,
				34,
				youHigh / 2 - 1,
				if place then 21 else 16,
				{ color = GOLD, max = 54 }
			)
			StallArt.pet(face, host.pet(), 90, math.round(youHigh / 2) - 1, 3)
		else
			StallArt.pet(face, host.pet(), 21, math.round(youHigh / 2) - 1, 2)
		end
		local after = if big or number == "" then 0 else RewardArt.width(number, size) + 7
		if after > 0 then
			RewardArt.words(face, number, from, one, size, { align = "Left", color = GOLD })
		end
		RewardArt.words(face, "YOU", from + after, one, size, { align = "Left", color = CREAM })
		LeaderArt.amount(
			face,
			board,
			Tops.say(board.key, mine),
			right,
			one,
			size,
			if big then 2 else 1,
			CREAM,
			true
		)
		local small = if big then 14.5 else 12
		while small > 12 and RewardArt.width(line, small) > right - from do
			small -= 0.5
		end
		if RewardArt.width(line, small) > right - from then
			for _, spare in SPARE do
				line = line:gsub(spare[1], spare[2])
			end
		end
		RewardArt.words(face, LeaderArt.clip(line, small, right - from), from, two, small, {
			align = "Left",
			color = GOLD,
		})
	end

	-- The tabs: a column beside the board, or a row at its top on an upright screen.
	local function drawTabs(place: (number) -> Box)
		tabLayer:ClearAllChildren()
		for i, board in LeaderArt.boards do
			local box, on = place(i), board.key == current
			local face = RewardArt.faces[if on then board.face else "navy"]
			local button = Screen.button(tabLayer, "", function()
				pick(board.key, period)
			end, { Name = board.key, BackgroundColor3 = face[1], Cue = "ui_tab_switch" })
			RewardArt.seat(button, box)
			-- Positions count from the button's face, which starts one cell in.
			if cell == 3 then
				RewardArt.icon(button, board.icon, 33 - cell, box.h / 2 - 3 - cell, 3)
				RewardArt.words(button, board.tab, 60 - cell, box.h / 2 - 1.5 - cell, 17, {
					align = "Left",
					color = face[2],
					max = box.w - 60 - 4 * cell,
				})
			else
				RewardArt.icon(button, board.icon, box.w / 2 - cell, math.round(box.h * 0.36) - cell, 2)
				RewardArt.words(button, board.short, box.w / 2 - cell, box.h - 12 - cell, 12, {
					color = face[2],
					max = box.w - 10,
				})
			end
		end
	end

	build = function()
		local size = shade.AbsoluteSize
		if size.X < 100 or size.Y < 100 then
			return
		end
		shape, cell = Board.shape(size), math.max(1, Screen.cell())
		local big, tall = shape == "big", shape == "tall"
		local count = #LeaderArt.boards
		local tabs: Box, between: number
		if big then
			local w = math.min(870, size.X - 213 - 18)
			local h = math.min(543, size.Y - 39)
			local x = math.round((size.X - w - 213) / 2)
			area = { x = x + 213, y = Board.middle(shade, shape, h), w = w, h = h }
			tabs, between = { x = x, y = 0, w = 198, h = 66 }, 14
		elseif tall then
			local w = math.min(size.X - 13, 500)
			local top = math.min(34, math.max(Board.top(shape), size.Y - 557))
			local h = math.min(size.Y - top - 5, 640)
			if size.Y >= Board.TABLET then
				top = Board.middle(shade, shape, h)
			end
			area = { x = math.round((size.X - w) / 2), y = top, w = w, h = h }
			tabs, between = { x = 0, y = 0, w = 0, h = 52 }, 6
		else
			local _, free = Screen.clear(size, 542)
			local w = math.clamp(free - 104, 380, 560)
			local middle = (Screen.clear(size, w + 92))
			local h = math.min(size.Y - 25, 330)
			area = { x = math.round(middle - (w + 92) / 2) + 92, y = 20, w = w, h = h }
			tabs, between = { x = area.x - 92, y = 0, w = 86, h = math.min(54, (h + 4) // count - 4) }, 6
			between = math.min(between, (h - count * tabs.h) // (count - 1))
		end
		window.place(area)

		-- A gamepad keeps its place.
		local selected = GuiService.SelectedObject
		local name = if selected and (selected:IsDescendantOf(body) or selected:IsDescendantOf(tabLayer))
			then selected.Name
			else nil
		body:ClearAllChildren()
		table.clear(moving)
		local board = LeaderArt.board(current)
		window.title(board.title, board.color)
		local side, y = if big then 42 else 28, if big then 48 else 30
		local inner = area.w - 2 * side
		if tall then
			local wide = (inner - between * (count - 1)) // count
			drawTabs(function(i)
				return {
					x = area.x + side + (i - 1) * (wide + between),
					y = area.y + y + 2,
					w = wide,
					h = tabs.h,
				}
			end)
			y += 62
		else
			local all = count * tabs.h + (count - 1) * between
			local top = math.round(area.y + (area.h - all) / 2)
			drawTabs(function(i)
				return { x = tabs.x, y = top + (i - 1) * (tabs.h + between), w = tabs.w, h = tabs.h }
			end)
		end
		local shown = host.boards[current]
		local rows, mine = shown and shown.rows[period], if shown then shown.mine[period] else 0
		local room = area.h - (if big then 33 else 22) - y
		if tall then
			local high = math.clamp(math.floor(room * 0.44), 180, 230) // cell * cell
			podium(board, { x = side, y = y, w = inner // cell * cell, h = high }, rows)
			listing(board, { x = side, y = y + high + 8, w = inner, h = room - high - 8 }, rows, mine)
		else
			local gap = if big then 15 else 8
			local wide = math.min(if big then 423 else 270, math.floor(inner * 0.54)) // cell * cell
			podium(board, { x = side, y = y, w = wide, h = room // cell * cell }, rows)
			listing(board, { x = side + wide + gap, y = y, w = inner - wide - gap, h = room }, rows, mine)
		end
		for _, move in moving do
			move(0, clock)
		end
		if name then
			GuiService.SelectedObject = (
				body:FindFirstChild(name)
				or tabLayer:FindFirstChild(name)
				or tabLayer:FindFirstChildWhichIsA("TextButton")
			) :: any
		end
	end

	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		build()
	end)
	build()
	if GuiService.SelectedObject then
		GuiService.SelectedObject = tabLayer:FindFirstChildWhichIsA("TextButton")
	end
	host.ask(current)

	return {
		shade = shade,
		-- A board came in.
		refresh = function(board: string)
			if board == current then
				build()
			end
		end,
		step = function(dt: number)
			second += dt
			if second >= 1 then
				second = 0
			end
			clock += if Screen.reduceMotion then 0 else dt
			for _, move in moving do
				move(if Screen.reduceMotion then 0 else dt, clock)
			end
		end,
	}
end

return Leaders
