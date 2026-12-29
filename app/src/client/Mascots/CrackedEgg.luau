--!strict
-- The starter pet: a speckled egg on the pets' 1 px outline, drawn in 2 px blocks so its cracks stay thin. Every
-- finished game cracks it further; after the second two eyes look out, after the third it is ready to open.
-- Units are the pets' own: feet at y = 31, centre at x = 0. The shell is sized in scale, so resizing it squashes it.

local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local Egg = {}

local W, H, UNIT = 23, 25, 2
local FOOT = 31
local TOP = 31 - H * UNIT -- y of the shell's highest block
local CHUNK = 9 -- blocks per strip: a gradient holds 20 keys, two for every colour change
local OUTLINE = Color3.fromHex("#0B0B12")
local COLORS: { [string]: Color3 } = {}
for key, hex in
	{
		h = "#FFFAF0",
		w = "#F6E6C8",
		s = "#E2C59C",
		d = "#C0956A",
		f = "#CF9A6B",
		K = "#45281B", -- crack
		L = "#FFF8EA", -- lit edge beside a crack
		D = "#1F100C", -- rim of the hole
		F = "#2F1B14", -- inside the hole
		W = "#FFF3DD", -- eye
		P = "#241A20", -- pupil
		S = "#77543F", -- eyelid
		i = "#B58A5F", -- inner wall
		I = "#7D5636",
	}
do
	COLORS[key] = Color3.fromHex(hex)
end
local GLOW = Color3.fromRGB(232, 132, 38)

-- Blocks either side of the middle column, row by row.
local HALF = { 3, 4, 5, 6, 7, 7, 8, 8, 9, 9, 10, 10, 10, 11, 11, 11, 11, 11, 11, 10, 10, 9, 8, 6, 4 }
local FRECKLES = "5,9 6,9 5,10 17,18 18,18 8,20 9,20 9,21 2,16 18,9 12,5 "
local shell: { { string } } = {} -- [row][column], both from 0; "." is empty
for y = 0, H - 1 do
	shell[y] = {}
	for x = 0, W - 1 do
		local half = HALF[y + 1]
		local u, v = (x - 11) / (half + 0.5), (y - 13) / 12
		local shade = u * 0.72 + v * 0.7
		shell[y][x] = if math.abs(x - 11) > half
			then "."
			elseif string.find(" " .. FRECKLES, ` {x},{y} `, 1, true) then "f"
			elseif ((x - 7) / 3.6) ^ 2 + ((y - 6) / 4.4) ^ 2 < 1 then "h"
			elseif shade > 1.02 or y == H - 1 then "d"
			elseif shade > 0.62 or (shade > 0.5 and (x + y) % 2 == 1) then "s"
			else "w"
	end
end

-- Cracks: { points }, joined by straight runs of blocks in the order they spread.
local function trace(...: { { number } }): { number }
	local list: { number } = {}
	for _, points in { ... } do
		for n = 2, #points do
			local a, b = points[n - 1], points[n]
			local steps = math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2]))
			for i = if n > 2 then 1 else 0, steps do
				local x = math.floor(a[1] + (b[1] - a[1]) * i / steps + 0.5)
				local y = math.floor(a[2] + (b[2] - a[2]) * i / steps + 0.5)
				table.insert(list, x + y * W)
			end
		end
	end
	return list
end
local CRACKS = {
	trace({ { 15, 2 }, { 16, 5 }, { 14, 7 } }),
	trace(
		{ { 14, 7 }, { 16, 10 }, { 15, 12 }, { 18, 13 } },
		{ { 18, 13 }, { 20, 14 }, { 22, 12 } },
		{ { 18, 13 }, { 16, 16 }, { 14, 14 }, { 12, 17 } }
	),
	trace(
		{ { 12, 17 }, { 9, 15 }, { 7, 17 }, { 5, 14 }, { 3, 15 }, { 0, 12 } },
		{ { 5, 14 }, { 5, 9 }, { 3, 7 } },
		{ { 12, 17 }, { 13, 20 }, { 11, 22 } },
		{ { 18, 13 }, { 19, 17 }, { 18, 19 } }
	),
	trace(
		{ { 7, 17 }, { 6, 20 }, { 8, 22 } },
		{ { 16, 5 }, { 18, 7 }, { 18, 9 } },
		{ { 5, 9 }, { 7, 5 }, { 6, 3 } },
		{ { 3, 15 }, { 3, 18 } },
		{ { 13, 20 }, { 16, 21 } }
	),
}
-- The jagged line from edge to edge is where the shell opens: its highest block in every column.
local SPLIT: { [number]: number } = {}
for _, at in trace({
	{ 22, 12 },
	{ 20, 14 },
	{ 18, 13 },
	{ 16, 16 },
	{ 14, 14 },
	{ 12, 17 },
	{ 9, 15 },
	{ 7, 17 },
	{ 5, 14 },
	{ 3, 15 },
	{ 0, 12 },
}) do
	local x, y = at % W, at // W
	SPLIT[x] = math.min(SPLIT[x] or H, y)
end
-- The hole: [row] = first and last column.
local HOLE: { [number]: { number } } = {
	[7] = { 8, 13 },
	[8] = { 6, 15 },
	[9] = { 5, 17 },
	[10] = { 5, 17 },
	[11] = { 4, 17 },
	[12] = { 5, 18 },
	[13] = { 5, 17 },
	[14] = { 6, 17 },
	[15] = { 8, 15 },
	[16] = { 10, 13 },
}
local function hollow(x: number, y: number): boolean
	local span = HOLE[y]
	return span ~= nil and x >= span[1] and x <= span[2]
end

export type Look = {
	stage: number, -- 0 a hairline .. 3 ready to open
	grow: number, -- 0..1 of the newest cracks that shows
	from: number, -- cracks up to this stage are already there; the rest grow
	hole: boolean,
	eyes: boolean,
	lid: number, -- 0 open, 1 half shut, 2 shut
	look: number, -- -1 left, 0 ahead, 1 right
	glow: number, -- 0..1 light behind the cracks
}

local function eye(x: number, y: number, look: Look): string?
	local left = if x >= 6 and x <= 9 then 6 elseif x >= 13 and x <= 16 then 13 else nil
	if not left or y < 9 or y > 13 then
		return nil
	end
	local i, j = x - left, y - 9
	local side = i == 0 or i == 3
	if side and (j == 0 or j == 4) then
		return "F"
	elseif look.lid == 2 then
		return if j == 2 or (j == 3 and not side) then "S" else "F"
	elseif look.lid == 1 and j < 2 then
		return "S"
	end
	local pupil = 1 + look.look
	return if (j == 2 or j == 3) and i >= pupil and i <= pupil + 1 then "P" else "W"
end

local sequences: { [string]: ColorSequence } = {}
-- Hard colour steps for one strip. `heat` (0..8) warms the cracks.
local function sequence(cells: string, heat: number): ColorSequence
	local key = if heat > 0 and string.find(cells, "K", 1, true) then cells .. heat else cells
	local made = sequences[key]
	if made then
		return made
	end
	local function color(at: number): Color3
		local glyph = string.sub(cells, at, at)
		return if glyph == "K" then COLORS.K:Lerp(GLOW, heat / 8) else COLORS[glyph]
	end
	local n = #cells
	local keys = { ColorSequenceKeypoint.new(0, color(1)) }
	for i = 2, n do
		if string.sub(cells, i, i) ~= string.sub(cells, i - 1, i - 1) then
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / n - 0.001, color(i - 1)))
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / n, color(i)))
		end
	end
	table.insert(keys, ColorSequenceKeypoint.new(1, color(n)))
	local result = ColorSequence.new(keys)
	sequences[key] = result
	return result
end

local function box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3): Frame
	return Screen.frame(parent, {
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		Position = UDim2.fromScale(x / (W * UNIT), y / (H * UNIT)),
		Size = UDim2.fromScale(w / (W * UNIT), h / (H * UNIT)),
	})
end

type Strip = { x: number, y: number, n: number, gradient: UIGradient, shown: string, heat: number }
type Paint = (x: number, y: number) -> string

-- Builds a shape's outline and one strip per row and CHUNK blocks. The silhouette stays; the colours can change.
local function build(parent: Frame, at: Paint): { Strip }
	local runs: { { number } } = {} -- x, y, n
	for y = 0, H - 1 do
		local x = 0
		while x < W do
			local first = x
			while x < W and at(x, y) ~= "." do
				x += 1
			end
			if x > first then
				table.insert(runs, { first, y, x - first })
			else
				x += 1
			end
		end
	end
	local open: { [string]: { number } } = {} -- outline blocks that can still grow downwards
	local rims: { { number } } = {}
	for _, run in runs do
		local key = `{run[1]}/{run[3]}`
		local rim = open[key]
		if rim and rim[2] + rim[4] == run[2] then
			rim[4] += 1
		else
			rim = { run[1], run[2], run[3], 1 }
			open[key] = rim
			table.insert(rims, rim)
		end
	end
	for _, rim in rims do
		box(parent, rim[1] * UNIT - 1, rim[2] * UNIT - 1, rim[3] * UNIT + 2, rim[4] * UNIT + 2, OUTLINE)
	end
	local strips: { Strip } = {}
	for _, run in runs do
		local pieces = math.ceil(run[3] / CHUNK)
		local x = run[1]
		for piece = 1, pieces do
			local n = (run[1] + math.floor(run[3] * piece / pieces)) - x
			local y = run[2]
			-- Each row reaches a little under the next one, so no dark line shows between them when the egg tilts.
			local under = 0.5
			for column = x, x + n - 1 do
				if y == H - 1 or at(column, y + 1) == "." then
					under = 0
				end
			end
			local strip = box(parent, x * UNIT, y * UNIT, n * UNIT, UNIT + under, Color3.new(1, 1, 1))
			table.insert(strips, {
				x = x,
				y = y,
				n = n,
				gradient = Ui.make("UIGradient", { Parent = strip }),
				shown = "",
				heat = 0,
			})
			x += n
		end
	end
	return strips
end

local function paint(strips: { Strip }, at: Paint, heat: number)
	for _, strip in strips do
		local cells = table.create(strip.n) :: { string }
		for i = 1, strip.n do
			cells[i] = at(strip.x + i - 1, strip.y)
		end
		local text = table.concat(cells)
		if text ~= strip.shown or (heat ~= strip.heat and string.find(text, "K", 1, true)) then
			strip.shown, strip.heat = text, heat
			strip.gradient.Color = sequence(text, heat)
		end
	end
end

local function sheet(parent: Instance, name: string): Frame
	return Screen.frame(parent, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(W * UNIT, H * UNIT),
	})
end

-- The opened shell: "Lid", "Wall" (the inside of the cup, behind the pet), "CupLeft" and "CupRight".
-- The frame's middle is the egg's, so it can spin as it falls.
function Egg.piece(parent: Instance, kind: string): Frame
	local frame = sheet(parent, kind)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(0, FOOT - H * UNIT / 2)
	local function at(x: number, y: number): string
		if y < 0 or y >= H or x < 0 or x >= W then
			return "."
		end
		if kind == "Wall" then
			return if y >= 11
					and y <= 17
					and math.abs(x - 11) <= HALF[y + 1] - 1
				then (if y < 13 then "I" else "i")
				else "."
		end
		local cell = shell[y][x]
		local above = y < SPLIT[x]
		if cell == "." or above ~= (kind == "Lid") then
			return "."
		elseif hollow(x, y) then
			return if kind ~= "Lid" then "." elseif y < 11 then "I" else "i"
		elseif kind ~= "Lid" then
			local seam = 11 + (if y % 6 < 3 then 0 else 1)
			if (x < seam) ~= (kind == "CupLeft") then
				return "."
			end
		end
		return cell
	end
	paint(build(frame, at), at, 0)
	return frame
end

-- A small picture from rows of characters ("." is empty), sized in scale so it fits any box.
function Egg.picture(parent: Instance, name: string, rows: { string }, palette: { [string]: string }): Frame
	local frame = Screen.frame(parent, { Name = name })
	local wide, tall = #rows[1], #rows
	local last: { [string]: { x: number, y: number, w: number, h: number, key: string } } = {}
	local list = {}
	for y, row in rows do
		local x = 1
		while x <= wide do
			local key = string.sub(row, x, x)
			local first = x
			while x <= wide and string.sub(row, x, x) == key do
				x += 1
			end
			if key ~= "." then
				local id = `{first}/{x}/{key}`
				local rect = last[id]
				if rect and rect.y + rect.h == y - 1 then
					rect.h += 1
				else
					rect = { x = first - 1, y = y - 1, w = x - first, h = 1, key = key }
					last[id] = rect
					table.insert(list, rect)
				end
			end
		end
	end
	for _, rect in list do
		Screen.frame(frame, {
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromHex(palette[rect.key]),
			Position = UDim2.fromScale(rect.x / wide, rect.y / tall),
			Size = UDim2.fromScale(rect.w / wide, rect.h / tall),
		})
	end
	return frame
end

export type Live = {
	held: boolean, -- a scene is posing the egg, so its own idle stops
	set: (Look) -> (),
	lean: (rotation: number, wide: number, tall: number) -> (),
}
local lives = setmetatable({} :: { [Instance]: Live? }, { __mode = "k" })

-- The controls of an egg on the stage; nil for every other pet.
function Egg.live(model: Instance): Live?
	return lives[model]
end

function Egg.still(stage: number): Look
	return {
		stage = stage,
		grow = 1,
		from = stage,
		hole = stage >= 2,
		eyes = true,
		lid = 0,
		look = 0,
		glow = if stage == 3 then 0.45 else 0,
	}
end

-- Now and then it rocks: someone is in there. More often, and harder, as it cracks.
local ROCK = { { 7, 2.5 }, { 4.6, 4 }, { 3.4, 5.5 }, { 1.7, 7 } } -- seconds between, degrees
local GAZE = { 0, 1, 1, 0, -1, -1 }

local function create(parent: Instance, stage: number): (Frame, Pixel.Animate)
	local model = Screen.frame(parent, { Name = "CrackedEgg", Size = UDim2.fromOffset(1, 1) })
	-- The balloon strings end just inside the shell, and stay there when it rocks or squashes.
	local tie = Screen.frame(model, { Name = "BalloonAnchor", Size = UDim2.fromOffset(1, 1) })
	local pivot = Screen.frame(
		model,
		{ Name = "Pivot", Position = UDim2.fromOffset(0, FOOT), Size = UDim2.fromOffset(1, 1) }
	)
	local body = sheet(pivot, "Shell")
	local strips = build(body, function(x, y)
		return if y >= H then "." else shell[y][x]
	end)
	local shown = ""
	local live: Live
	live = {
		held = false,
		set = function(look: Look)
			local heat = math.floor(math.clamp(look.glow, 0, 1) * 8 + 0.5)
			local spread = 0
			for n = look.from + 2, look.stage + 1 do
				spread += #CRACKS[n]
			end
			local left = math.ceil(spread * math.clamp(look.grow, 0, 1))
			local key =
				`{look.stage}/{look.from}/{left}/{look.hole}/{look.eyes}/{look.lid}/{look.look}/{heat}`
			if key == shown then
				return
			end
			shown = key
			local lines: { [number]: boolean } = {}
			for n = 1, look.stage + 1 do
				for _, at in CRACKS[n] do
					if n > look.from + 1 then
						left -= 1
						if left < 0 then
							break
						end
					end
					lines[at] = true
				end
			end
			paint(strips, function(x, y)
				local cell = shell[y][x]
				if cell == "." then
					return "."
				elseif look.hole and hollow(x, y) then
					local inside = if look.eyes then eye(x, y, look) else nil
					if inside then
						return inside
					end
					return if hollow(x - 1, y)
							and hollow(x + 1, y)
							and hollow(x, y - 1)
							and hollow(x, y + 1)
						then "F"
						else "D"
				elseif lines[x + y * W] then
					return "K"
				end
				return if cell ~= "f"
						and x < W - 1
						and lines[x + 1 + y * W]
						and not (look.hole and hollow(x + 1, y))
					then "L"
					else cell
			end, heat)
		end,
		lean = function(rotation: number, wide: number, tall: number)
			pivot.Rotation = rotation
			body.Size = UDim2.fromOffset(W * UNIT * wide, H * UNIT * tall)
			local reach, angle = (FOOT - TOP - 3) * tall, math.rad(rotation)
			tie.Position = UDim2.fromOffset(math.sin(angle) * reach, FOOT - math.cos(angle) * reach)
		end,
	}
	lives[model] = live
	live.set(Egg.still(stage))
	live.lean(0, 1, 1)
	local rock = ROCK[stage + 1]
	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, _flight, clock)
			if live.held then
				return
			end
			local look = Egg.still(stage)
			if clock == 0 then
				live.set(look)
				live.lean(0, 1, 1)
				return
			end
			local blink = clock % 4.3
			look.lid = if flinch > 0
					or blink < 0.13
					or (blink > 0.3 and blink < 0.4)
				then 2
				elseif lift < 0.1 and math.floor(clock / 5) % 3 == 2 then 1
				else 0
			look.look = if lift > 0.1 then 0 else GAZE[math.floor(clock / 1.25) % 6 + 1]
			if stage == 3 then
				look.glow = 0.45 + 0.35 * math.sin(clock * 4)
			end
			live.set(look)
			local beat = t % rock[1]
			local swing = if beat < 0.7
				then math.sin(beat * 26) * rock[2] * (1 - beat / 0.7) * (1 - math.min(1, lift))
				else 0
			live.lean(swing, 1, 1)
		end, { model = model, crouch = 4, rise = 3, pitch = -3, stopPitch = 7 })
end

function Egg.builder(stage: number): Pixel.Builder
	return function(parent)
		return create(parent, stage)
	end
end

return Egg
