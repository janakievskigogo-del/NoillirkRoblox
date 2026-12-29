--!strict
-- Noillirk Prime faces forward, with mirrored seraphim wings and a long, plated S-coil.
-- During ascent the spine follows the head's trail from the perch into the sky.
local Pixel = require(script.Parent.Pixel)
local Plumage = require(script.Parent.Plumage)
local PrimeFlight = require(script.Parent.PrimeFlight)
local Screen = require(script.Parent.Parent.Screen)

local CELL = 3
local WIDTH, HEIGHT = 60, 56
local LEFT, TOP = -90, -102
local SPINE = {
	Vector2.new(30, 20),
	Vector2.new(25, 22),
	Vector2.new(20, 26),
	Vector2.new(19, 32),
	Vector2.new(25, 36),
	Vector2.new(33, 36),
	Vector2.new(40, 39),
	Vector2.new(41, 44),
	Vector2.new(35, 48),
	Vector2.new(27, 49),
	Vector2.new(19, 48),
}
local SPANS = #SPINE - 1
local SLICES_PER_SPAN = 2
local SEGMENTS = SPANS * SLICES_PER_SPAN
local SPINE_STEPS = 10
-- Reserve the rest of the existing rig budget for the wings, face and joint markers.
local BODY_STRIPS = 115
local FLIGHT_STRIPS = 60 -- extra ones for the cloud climb, made on the first one
-- One strip spans the whole idle coil. A row too busy for one gradient gets up to LAYERS overlays, standing on that row.
local STRIP_CELLS, STRIP_LEFT = 40, 22
local LAYERS = 2
-- Paints a strip stays clear before an overlay may take it, so its last picture is gone from the screen.
local REST = 4
local BLANK = string.rep(".", STRIP_CELLS)
local CLEAR = NumberSequence.new(1)
local lightDirection = Vector3.new(-0.35, -0.75, 0.55)
local LIGHT = lightDirection / lightDirection.Magnitude
local INK = "o"

-- Gold horns frame the brow, with bright eyes, whiskered silver cheeks and a dark open jaw.
local HEAD = {
	".y................y.",
	".yg..............gy.",
	"..yg............gy..",
	"...ygh........hgy...",
	"....ygh..yy..hgy....",
	"..e..hggrrrrggh..e..",
	".eww.vrrrqqrrrv.wwe.",
	".ewcrrrqqqqqqrrrcwe.",
	"ewcvqixpppppxiqvcwe",
	"ewcqqioxrrrxoiqqcwe",
	".ewccewrrrrweccwe..",
	".ewwwccvvvvccwwwe..",
	"..ewcccoooooeccwe..",
	"...eccxommmoxcce...",
	"....eecccccccee....",
	".....evwwwwve......",
	".......eeee........",
}

local PALETTE: { [string]: Color3 } = {
	o = Color3.fromHex("#0B101B"),
	d = Color3.fromHex("#1E1442"),
	p = Color3.fromHex("#3B1F7A"),
	q = Color3.fromHex("#5B34B0"),
	r = Color3.fromHex("#8A6BE0"),
	v = Color3.fromHex("#C4B5FD"),
	w = Color3.fromHex("#F1F5F9"),
	c = Color3.fromHex("#FFF7E6"),
	e = Color3.fromHex("#A9B4CC"),
	u = Color3.fromHex("#F2E3B3"),
	y = Color3.fromHex("#FEF08A"),
	g = Color3.fromHex("#FACC15"),
	h = Color3.fromHex("#D99A1E"),
	i = Color3.fromHex("#FDAB39"),
	x = Color3.fromHex("#FFFFFF"),
	t = Color3.fromHex("#67E8F9"),
	m = Color3.fromHex("#F0ABFC"),
}
local STARS = { "x", "t", "y", "m" }
local SCALE_TONES = { "d", "p", "q", "r" }
local function unitOr(vector: Vector2, fallback: Vector2): Vector2
	local length = vector.Magnitude
	return if length > 1e-4 then vector / length else fallback
end

local ARM = unitOr(Vector2.new(-0.74, -0.67), -Vector2.xAxis)
local SHOULDER = Vector2.new(24, 18)
local REACH = 13
local IDLE_AXIS = Vector2.new(1, 0.26)
local UNCOIL_OMEGA = 8.5
local UNCOIL_SPEED = 1.6
local TAU = 2 * math.pi
local GLIDE_END = 0.16
local SWIM_START = 0.085
local SWIM_RAMP = 0.08
local SWIM_TAPER = 0.85
local SWIM_AMPLITUDE = 24
local SWIM_RATE = 5.5 * math.pi / (1 - SWIM_START)
local HEAD_RISE = 14
local HUD_CLEARANCE = 24
local VIRTUAL_RISE = 450
local RISE_TAPER = 0.86
local RISE_BRAKE = 0.42
local EXTENDED_SPACING = 1.08
local TRAIL_CAPACITY = 512
local TRAIL_STEP = 2
local TRAIL_PROGRESS_STEP = 1 / 240
local TRAIL_BLEND = 32
local BEND_NECK, BEND_TAIL = math.rad(14), math.rad(9)
local ROTATION_NECK, ROTATION_TAIL = 0.03, 0.05
local BANK_OMEGA = 75
local CALM = 0.6
local HEAD_TURN_SPEED = math.rad(1080)

type Sample = { point: Vector2, normal: Vector2, along: number, travel: number }
type Slice = {
	pivot: Vector2,
	fill: { { string? } },
	left: number,
	top: number,
	right: number,
	bottom: number,
	at: Vector2,
	angle: number,
	hidden: boolean?, -- inside a cloud
}
type Raster = { [number]: { [number]: string } }
type ArtPose = { points: { Vector2 }, at: Vector2, angle: number, zoom: number }

local function toPixels(cell: Vector2): Vector2
	return Vector2.new(LEFT + cell.X * CELL, TOP + cell.Y * CELL)
end

local function rotate(offset: Vector2, angle: number): Vector2
	local c, s = math.cos(angle), math.sin(angle)
	return Vector2.new(offset.X * c - offset.Y * s, offset.X * s + offset.Y * c)
end

local function signedAngle(from: Vector2, to: Vector2): number
	return math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to))
end

local function wrap(angle: number): number
	return math.pi - (math.pi - angle) % TAU
end

local function followAngle(current: number, target: number, maxStep: number): number
	return current + math.clamp(wrap(target - current), -maxStep, maxStep)
end

local function smoothstep(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function smoothstepRate(u: number): number
	u = math.clamp(u, 0, 1)
	return 6 * u * (1 - u)
end

-- Distance travelled when speed ramps from 0 to 1 across this interval.
local function rampDistance(progress: number, first: number, last: number): number
	local u = math.clamp((progress - first) / (last - first), 0, 1)
	return (last - first) * u ^ 3 * (1 - u / 2) + math.max(progress - last, 0)
end

local function swimPath(
	progress: number,
	startHead: Vector2,
	laneOffset: number
): (Vector2, Vector2, number, number, number)
	local glide = math.max(1 - progress / GLIDE_END, 0)
	local ramp = (progress - SWIM_START) / SWIM_RAMP
	local taper = (1 - progress) / (1 - SWIM_TAPER)
	local fadeIn, fadeOut = smoothstep(ramp), smoothstep(taper)
	local weight = fadeIn * fadeOut
	local weightRate = smoothstepRate(ramp) / SWIM_RAMP * fadeOut
		- fadeIn * smoothstepRate(taper) / (1 - SWIM_TAPER)
	local phase = SWIM_RATE * math.max(progress - SWIM_START, 0)
	local s, c = math.sin(phase), math.cos(phase)
	local lateral = laneOffset * (glide * glide - 1) + SWIM_AMPLITUDE * weight * s
	local lateralRate = -2 * laneOffset * glide / GLIDE_END
		+ SWIM_AMPLITUDE * (weightRate * s + weight * SWIM_RATE * c)
	local rise = HEAD_RISE * progress * (2 - progress)
	local forward = VIRTUAL_RISE * (progress - RISE_BRAKE * rampDistance(progress, RISE_TAPER, 1))
	local riseRate = 2 * HEAD_RISE * (1 - progress)
		+ VIRTUAL_RISE * (1 - RISE_BRAKE * smoothstep((progress - RISE_TAPER) / (1 - RISE_TAPER)))
	return startHead + Vector2.new(lateral, -rise - forward),
		Vector2.new(lateralRate, -riseRate),
		forward,
		phase,
		weight
end

local function sampleSpine(): { Sample }
	local points: { Vector2 } = {}
	for i = 1, SPANS do
		local a, b = SPINE[math.max(1, i - 1)], SPINE[i]
		local c, d = SPINE[i + 1], SPINE[math.min(#SPINE, i + 2)]
		for step = 0, SPINE_STEPS - 1 do
			local t = step / SPINE_STEPS
			points[#points + 1] = b
				+ 0.5
					* ((c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ^ 2 + (3 * b - a - 3 * c + d) * t ^ 3)
		end
	end
	points[#points + 1] = SPINE[#SPINE]
	local samples, travel = {}, 0
	for i, point in points do
		local before, after = points[math.max(1, i - 1)], points[math.min(#points, i + 1)]
		local tangent = unitOr(after - before, -Vector2.xAxis)
		travel += (point - before).Magnitude
		samples[i] = {
			point = point,
			normal = Vector2.new(tangent.Y, -tangent.X),
			along = (i - 1) / SPINE_STEPS,
			travel = travel,
		}
	end
	return samples
end

local function radius(along: number): number
	return 1.35 + 2.5 * (1 - (along / SPANS) ^ 1.45)
end

local function skin(side: number, r: number, sample: Sample, x: number, y: number): string
	local v = side / r
	local normal = sample.normal
	local light = normal.X * v * LIGHT.X
		+ normal.Y * v * LIGHT.Y
		+ math.sqrt(math.max(0, 1 - v * v)) * LIGHT.Z
	if v > 0.07 then
		local plate = sample.travel / 2.4 + v ^ 2 * 0.32
		if plate % 1 < 0.24 then
			return if v > 0.55 then "e" else "u"
		end
		return if light > 0.5 then "c" elseif light > 0.24 then "w" else "e"
	end
	local row = math.floor((side + r) / 1.25)
	local scale = sample.travel / 1.8 + row * 0.5
	local tone = if light > 0.63 then 4 elseif light > 0.39 then 3 elseif light > 0.16 then 2 else 1
	if scale % 1 < 0.24 then
		tone = math.max(1, tone - 1)
	end
	if tone >= 2 and Plumage.hash(x, y, 3) < 0.08 then
		return STARS[(x + y) % #STARS + 1]
	end
	return SCALE_TONES[tone]
end

-- Assign each cell to the nearest spine slice. Overlapping slices keep a continuous
-- silhouette as their rigid centers and tangents follow the travelling wave.
local function sculptBody(samples: { Sample }): (Plumage.Grid, { { Sample? } })
	local body = Plumage.grid(WIDTH, HEIGHT)
	local owners: { { Sample? } } = {}
	for y = 1, HEIGHT do
		owners[y] = {}
		for x = 1, WIDTH do
			local point = Vector2.new(x - 0.5, y - 0.5)
			local best, distance = samples[1], math.huge
			for _, sample in samples do
				local d = (point - sample.point).Magnitude
				if d < distance then
					best, distance = sample, d
				end
			end
			local r = radius(best.along)
			local side = (point - best.point):Dot(best.normal)
			local fin = (1 - (best.travel / 3.7) % 1) * 2 * (1 - best.along / SPANS)
			if distance <= r then
				body.cells[y][x] = skin(side, r, best, x, y)
				owners[y][x] = best
			elseif side < 0 and best.along > 0.7 and best.along < SPANS - 1 and distance < r + fin then
				body.cells[y][x] = if distance > r + fin - 0.7 then "g" else "v"
				owners[y][x] = best
			end
		end
	end
	local tip = samples[#samples]
	local back = unitOr(SPINE[#SPINE] - SPINE[#SPINE - 1], -Vector2.xAxis)
	for _, lobe in { { -43, 6 }, { 43, 6 }, { -23, 7.5 }, { 23, 7.5 }, { 0, 8.5 } } do
		Plumage.feather(
			body,
			tip.point - back,
			rotate(back, math.rad(lobe[1])),
			lobe[2],
			1.6,
			function(along, across)
				if along > 0.75 or (along > 0.36 and math.abs(across) > 0.73) then
					return if across < 0 then "y" else "g"
				end
				return if along < 0.32 then "q" elseif across < -0.22 then "v" else "r"
			end
		)
	end
	for y = 1, HEIGHT do
		for x = 1, WIDTH do
			if body.cells[y][x] ~= "." and not owners[y][x] then
				owners[y][x] = tip
			end
		end
	end
	return body, owners
end

local function sculptWing(): Plumage.Grid
	local wing = Plumage.grid(WIDTH, HEIGHT)
	Plumage.wing(wing, {
		x = SHOULDER.X,
		y = SHOULDER.Y,
		arm = ARM,
		reach = REACH,
		feathers = 9,
		root = { hi = "y", main = "g", lo = "h" },
		rootAlt = { hi = "c", main = "w", lo = "e" },
		mid = { hi = "c", main = "u", lo = "e" },
		tip = { hi = "v", main = "r", lo = "q" },
		stars = STARS,
		starDensity = 0.045,
		seed = 24,
		spread = { 35, 121 },
	})
	Plumage.outline(wing, INK)
	return wing
end

local function overhang(sample: Sample): number
	local fin = 2 * (1 - sample.along / SPANS)
	return (radius(sample.along) + fin) * math.tan(BEND_NECK) + 1
end

local function bodySlices(samples: { Sample }, pivots: { Vector2 }): { Slice }
	local body, owners = sculptBody(samples)
	local slices: { Slice } = {}
	local samplesPerSlice = SPINE_STEPS / SLICES_PER_SPAN
	for i, pivot in pivots do
		local a, b = samples[(i - 1) * samplesPerSlice + 1], samples[i * samplesPerSlice + 1]
		-- Arc distances are in cells. Extend both ends by the outside corner's travel and one cell.
		local first, last = a.travel - overhang(a), b.travel + overhang(b)
		local left, top, right, bottom = WIDTH, HEIGHT, 1, 1
		local fill: { { string? } } = {}
		for y = 1, HEIGHT do
			local row: { string? } = {}
			for x = 1, WIDTH do
				local owner = owners[y][x]
				if owner and owner.travel >= first and owner.travel <= last then
					row[x] = body.cells[y][x]
					left, top, right, bottom = math.min(left, x), math.min(top, y), math.max(right, x), y
				end
			end
			fill[y] = row
		end
		slices[i] = {
			pivot = pivot,
			fill = fill,
			left = left,
			top = top,
			right = right,
			bottom = bottom,
			at = pivot,
			angle = 0,
		}
	end
	return slices
end

local function rasterSlice(slice: Slice, fills: Raster, min: Vector2, max: Vector2): (Vector2, Vector2)
	local c, s = math.cos(slice.angle), math.sin(slice.angle)
	local first = toPixels(Vector2.new(slice.left - 1, slice.top - 1)) - slice.pivot
	local last = toPixels(Vector2.new(slice.right, slice.bottom)) - slice.pivot
	local origin = slice.at + rotate((first + last) * 0.5, slice.angle)
	local half = (last - first) * 0.5
	local extent =
		Vector2.new(half.X * math.abs(c) + half.Y * math.abs(s), half.X * math.abs(s) + half.Y * math.abs(c))
	local left, top = math.floor((origin.X - extent.X) / CELL), math.floor((origin.Y - extent.Y) / CELL)
	local right, bottom = math.floor((origin.X + extent.X) / CELL), math.floor((origin.Y + extent.Y) / CELL)
	local px, py = slice.pivot.X - LEFT, slice.pivot.Y - TOP
	for y = top, bottom do
		local row = fills[y]
		if not row then
			row = {}
			fills[y] = row
		end
		local dy = (y + 0.5) * CELL - slice.at.Y
		for x = left, right do
			local dx = (x + 0.5) * CELL - slice.at.X
			local sx = math.floor((px + c * dx + s * dy) / CELL) + 1
			local sy = math.floor((py - s * dx + c * dy) / CELL) + 1
			local source = slice.fill[sy]
			local glyph = source and source[sx]
			if glyph then
				row[x] = glyph
			end
		end
	end
	return Vector2.new(math.min(min.X, left), math.min(min.Y, top)),
		Vector2.new(math.max(max.X, right), math.max(max.Y, bottom))
end

local function bodyPainter(model: Frame, slices: { Slice }): (() -> (), (Vector2) -> number, (number) -> ())
	local layer = Screen.frame(model, { Name = "BodyArt", ZIndex = 2, Size = UDim2.fromOffset(1, 1) })
	-- The engine may draw a strip's new colours a frame or more after its new size and place, which smeared old
	-- patterns across the body. So a strip never moves or resizes while it shows anything: each one covers a fixed
	-- run of STRIP_CELLS cells on the raster and only its colours change. A late one shows its last correct pixels.
	type Strip = {
		frame: Frame,
		gradient: UIGradient,
		pattern: string,
		key: number?,
		used: number,
	}
	type Spot = { column: number, y: number, depth: number, pattern: string, lost: number }
	local strips: { Strip } = {}
	local function addStrip()
		local frame = Screen.frame(layer, {
			Visible = false,
			BackgroundTransparency = 0,
			BackgroundColor3 = PALETTE.x,
			Size = UDim2.fromOffset(STRIP_CELLS * CELL, CELL),
		})
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = CLEAR
		gradient.Parent = frame
		table.insert(strips, { frame = frame, gradient = gradient, pattern = BLANK, key = nil, used = 0 })
	end
	for _ = 1, BODY_STRIPS do
		addStrip()
	end
	-- A wide swim repaints most of the body every frame, so it needs spares to let each strip clear before it moves.
	local function addSpares(count: number)
		while #strips < BODY_STRIPS + count do
			addStrip()
		end
	end
	local fills: Raster = {}
	local repairs: Raster = {}
	local cells: { string } = {}
	local owner: { [number]: Strip? } = {}
	local extents: { { y: number, first: number, last: number } } = {}
	local rows, paints = 0, 0

	-- A ColorSequence holds twenty keys, so ten runs. A busier row merges its shortest runs into a neighbour; overlays
	-- then put the lost scales back. Each pass removes one run.
	local function simplify(row: { string }): boolean
		local touched = false
		while true do
			local starts: { number } = { 1 }
			for i = 2, STRIP_CELLS do
				if row[i] ~= row[i - 1] then
					table.insert(starts, i)
				end
			end
			local runs = #starts
			if runs <= 10 then
				return touched
			end
			local function solid(run: number): boolean
				local glyph = if starts[run] then row[starts[run]] else "."
				return glyph ~= "." and glyph ~= INK
			end
			local spare, into, shortest = runs, runs - 1, math.huge
			for run = 1, runs do
				local other = if solid(run - 1) then run - 1 elseif solid(run + 1) then run + 1 else 0
				local length = (starts[run + 1] or STRIP_CELLS + 1) - starts[run]
				if solid(run) and other > 0 and length < shortest then
					spare, into, shortest = run, other, length
				end
			end
			local glyph = row[starts[into]]
			for i = starts[spare], (starts[spare + 1] or STRIP_CELLS + 1) - 1 do
				row[i] = glyph
			end
			touched = true
		end
	end

	local function recolor(strip: Strip, pattern: string)
		if strip.pattern == pattern then
			return
		end
		strip.pattern = pattern
		if pattern == BLANK then
			strip.gradient.Transparency = CLEAR
			return
		end
		local colors: { ColorSequenceKeypoint } = {}
		local opacity: { NumberSequenceKeypoint } = {}
		local function key(time: number, glyph: string)
			table.insert(colors, ColorSequenceKeypoint.new(time, PALETTE[glyph] or PALETTE.o))
			table.insert(opacity, NumberSequenceKeypoint.new(time, if glyph == "." then 1 else 0))
		end
		key(0, pattern:sub(1, 1))
		for i = 2, STRIP_CELLS do
			local glyph, previous = pattern:sub(i, i), pattern:sub(i - 1, i - 1)
			if glyph ~= previous then
				local time = (i - 1) / STRIP_CELLS
				key(time - 0.001, previous)
				key(time, glyph)
			end
		end
		key(1, pattern:sub(STRIP_CELLS, STRIP_CELLS))
		strip.gradient.Color = ColorSequence.new(colors)
		strip.gradient.Transparency = NumberSequence.new(opacity)
	end

	-- Depth 0 is the row itself, 1 and up are its overlays.
	local function spotKey(column: number, y: number, depth: number): number
		return (y * 256 + column) * 8 + depth
	end

	-- The strip already standing on this spot, or else the one that has been clear the longest.
	local function stripAt(column: number, y: number, depth: number): Strip?
		local key = spotKey(column, y, depth)
		local held = owner[key]
		if held then
			held.used = paints
			return held
		end
		local free = strips[1]
		for _, strip in strips do
			if strip.used < free.used then
				free = strip
			end
		end
		if paints - free.used < (if depth > 0 then REST else 1) and free.key then
			return nil
		end
		if free.key then
			owner[free.key] = nil
		end
		free.key, free.used = key, paints
		owner[key] = free
		free.frame.ZIndex = if depth > 0 then 2 else 1
		free.frame.Position = UDim2.fromOffset((column * STRIP_CELLS - STRIP_LEFT) * CELL, y * CELL)
		free.frame.Visible = true
		return free
	end

	local function paint()
		for _, row in fills do
			table.clear(row)
		end
		local min, max = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for i = #slices, 1, -1 do
			if not slices[i].hidden then
				min, max = rasterSlice(slices[i], fills, min, max)
			end
		end
		if max.X < min.X then
			-- The whole dragon is inside a cloud.
			min, max = Vector2.zero, -Vector2.one
		end
		-- Close one-cell concave cuts before outlining. Sample the original neighbours so the repair
		-- stays one cell wide, including where the tapered tail rotates off the pixel grid.
		for y = min.Y, max.Y do
			local row, above, below = fills[y], fills[y - 1], fills[y + 1]
			if row then
				local repaired = repairs[y] or {}
				repairs[y] = repaired
				table.clear(repaired)
				for x = min.X, max.X do
					if not row[x] then
						local left, right = row[x - 1], row[x + 1]
						local up, down = above and above[x], below and below[x]
						if left and right and (up or down) then
							repaired[x] = up or down
						elseif up and down and (left or right) then
							repaired[x] = left or right
						end
					end
				end
			end
		end
		for y = min.Y, max.Y do
			local row, repaired = fills[y], repairs[y]
			if row and repaired then
				for x, glyph in repaired do
					row[x] = glyph
				end
			end
		end
		-- Rasterise the fill union first, then draw its outline on the same pixel grid.
		rows = 0
		paints += 1
		local firstColumn = math.floor((min.X - 1 + STRIP_LEFT) / STRIP_CELLS)
		local lastColumn = math.floor((max.X + 1 + STRIP_LEFT) / STRIP_CELLS)
		local drawn: { Spot } = {}
		local details: { Spot } = {}
		for y = min.Y - 1, max.Y + 1 do
			local above, row, below = fills[y - 1], fills[y], fills[y + 1]
			local first, last = math.huge, -math.huge
			for column = firstColumn, lastColumn do
				local filled = false
				for i = 1, STRIP_CELLS do
					local x = column * STRIP_CELLS - STRIP_LEFT + i - 1
					local glyph = row and row[x]
					if
						not glyph
						and (
							(row and (row[x - 1] or row[x + 1]))
							or (above and (above[x - 1] or above[x] or above[x + 1]))
							or (below and (below[x - 1] or below[x] or below[x + 1]))
						)
					then
						glyph = INK
					end
					cells[i] = glyph or "."
					if glyph then
						filled = true
						first, last = math.min(first, x), math.max(last, x)
					end
				end
				if filled then
					local exact = table.concat(cells)
					if simplify(cells) then
						-- Each overlay repaints lost cells until it holds ten runs itself; the next one takes the rest.
						local reached = 0
						for overlay = 1, LAYERS do
							local pattern = table.create(STRIP_CELLS, ".")
							local runs, lost = 1, 0
							for i = reached + 1, STRIP_CELLS do
								local glyph = exact:sub(i, i)
								if cells[i] ~= glyph then
									local before = if i > 1 then pattern[i - 1] else ""
									-- One run for this colour and one for the gap after it, unless it carries on.
									local more = if before == glyph then 0 elseif before == "." then 2 else 1
									if runs + more > 10 then
										break
									end
									runs += more
									lost += 1
									pattern[i] = glyph
								end
								reached = i
							end
							if lost == 0 then
								break
							end
							table.insert(details, {
								column = column,
								y = y,
								depth = overlay,
								pattern = table.concat(pattern),
								lost = lost,
							})
						end
					end
					table.insert(
						drawn,
						{ column = column, y = y, depth = 0, pattern = table.concat(cells), lost = 0 }
					)
					local held = owner[spotKey(column, y, 0)]
					if held then
						held.used = paints
					end
				end
			end
			if last >= first then
				rows += 1
				local extent = extents[rows]
				if extent then
					extent.y, extent.first, extent.last = y, first, last
				else
					extents[rows] = { y = y, first = first, last = last }
				end
			end
		end
		for _, spot in drawn do
			local strip =
				assert(stripAt(spot.column, spot.y, 0), "Noillirk Prime body exceeds its scanline budget")
			recolor(strip, spot.pattern)
		end
		-- Overlays use whatever strips are left: first those already in place, then the rows that lost the most.
		table.sort(details, function(a, b)
			local heldA = owner[spotKey(a.column, a.y, a.depth)] ~= nil
			local heldB = owner[spotKey(b.column, b.y, b.depth)] ~= nil
			if heldA ~= heldB then
				return heldA
			end
			return a.lost > b.lost
		end)
		for _, spot in details do
			local strip = stripAt(spot.column, spot.y, spot.depth)
			if not strip then
				break
			end
			recolor(strip, spot.pattern)
		end
		-- Strips off the body stay where they are and clear, ready for the next free spot.
		for _, strip in strips do
			if strip.used < paints then
				recolor(strip, BLANK)
			end
		end
	end

	local function topOn(axis: Vector2): number
		local top = math.huge
		for i = 1, rows do
			local extent = extents[i]
			local x = if axis.X < 0 then extent.last + 1 else extent.first
			local y = extent.y + (if axis.Y < 0 then 1 else 0)
			top = math.min(top, (x * axis.X + y * axis.Y) * CELL)
		end
		return top
	end
	return paint, topOn, addSpares
end

local function artPose(rows: { string }, pivot: Vector2): ArtPose
	local points = {}
	for y, row in rows do
		local first = row:find("[^.]")
		if first then
			local last = #row - (row:reverse():find("[^.]") or 1) + 1
			for _, edge in { y - 1, y } do
				points[#points + 1] = toPixels(Vector2.new(first - 1, edge)) - pivot
				points[#points + 1] = toPixels(Vector2.new(last, edge)) - pivot
			end
		end
	end
	return { points = points, at = pivot, angle = 0, zoom = 1 }
end

local function hudBottom(root: Instance): number?
	local host = root.Parent
	if not host or host.Name ~= "LocalStage" or not host.Parent then
		return nil
	end
	local gui = host.Parent.Parent
	if not gui then
		return nil
	end
	local scene, controls = gui:FindFirstChild("Scene"), gui:FindFirstChild("Controls")
	local world = scene and scene:FindFirstChild("World")
	local hud = controls and controls:FindFirstChild("ClimbHud")
	local band, progress = world and world:FindFirstChild("Band"), hud and hud:FindFirstChild("Progress")
	local bottom = -math.huge
	for _, panel in { band, progress } do
		if panel and panel:IsA("GuiObject") and panel.Visible then
			bottom = math.max(bottom, panel.AbsolutePosition.Y + panel.AbsoluteSize.Y)
		end
	end
	return if bottom > -math.huge then bottom else nil
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#3B1F7A", "#1E1442", "#FFF7E6", "#FACC15", nil, {
		outline = PALETTE.o,
		palette = PALETTE,
	}, "scanlines")

	-- Center the anchor on Roblox's rotation pivot. Marker positions use the same pivot.
	local center = Vector2.one
	local function hinged(rows: { string }, at: Vector2, name: string): Frame
		-- Consecutive identical stripes can share a gradient and a single GUI box.
		local stripes, heights = table.clone(rows), {}
		local first = 1
		for i, row in rows do
			if i > 1 and row == rows[i - 1] then
				stripes[i] = ""
			else
				first = i
			end
			heights[first] = i - first + 1
		end
		local layer = part(LEFT, TOP, stripes, 0)
		for _, child in layer:GetChildren() do
			if child:IsA("GuiObject") then
				local y = child.Position.Y.Offset
				local w, h = child.Size.X.Offset, CELL * heights[y / CELL + 1]
				child.Size = UDim2.fromOffset(w, h)
			end
		end
		Pixel.hinge(layer, at.X, at.Y, true)
		layer.Name = name
		layer.Size = UDim2.fromOffset(2, 2)
		layer.AnchorPoint = center / 2
		for _, child in layer:GetChildren() do
			if child:IsA("GuiObject") then
				child.Position += UDim2.fromOffset(center.X, center.Y)
			end
		end
		return layer
	end

	local function marker(layer: Frame, name: string, at: Vector2): Frame
		return Screen.frame(
			layer,
			{ Name = name, Position = UDim2.fromOffset(at.X + center.X, at.Y + center.Y) }
		)
	end

	local wingRows = Plumage.rows(sculptWing())
	local mirrored = {}
	for y, row in wingRows do
		mirrored[y] = row:reverse()
	end
	local leftSocket = toPixels(SHOULDER)
	local rightSocket = toPixels(Vector2.new(WIDTH - SHOULDER.X, SHOULDER.Y))
	local leftWing = hinged(wingRows, leftSocket, "LeftWing")
	local rightWing = hinged(mirrored, rightSocket, "RightWing")
	local leftReach, rightReach = Instance.new("UIScale"), Instance.new("UIScale")
	leftReach.Parent, rightReach.Parent = leftWing, rightWing
	local featherTip = Vector2.new(-18.5, -15) * CELL
	marker(leftWing, "LeftWingTip", featherTip)
	marker(rightWing, "RightWingTip", Vector2.new(-featherTip.X, featherTip.Y))

	local samples = sampleSpine()
	local segments: { Frame } = {}
	local pivots: { Vector2 } = {}
	local joints: { Vector2 } = {}
	local distance = { 0 }
	local idleDistance = { 0 }
	for i = 1, SEGMENTS + 1 do
		joints[i] = toPixels(samples[(i - 1) * (SPINE_STEPS / SLICES_PER_SPAN) + 1].point)
		if i > 1 then
			distance[i] = distance[i - 1] + (joints[i] - joints[i - 1]).Magnitude
		end
		if i > SLICES_PER_SPAN and (i - 1) % SLICES_PER_SPAN == 0 then
			local knot = (i - 1) / SLICES_PER_SPAN + 1
			idleDistance[knot] = idleDistance[knot - 1] + (joints[i] - joints[i - SLICES_PER_SPAN]).Magnitude
		end
	end
	for i = 1, SEGMENTS do
		local midpoint = (joints[i] + joints[i + 1]) * 0.5
		local pivot = Vector2.new(math.round(midpoint.X), math.round(midpoint.Y))
		pivots[i] = pivot
		segments[i] = Screen.frame(model, {
			Name = "Spine" .. i,
			Position = UDim2.fromOffset(pivot.X, pivot.Y),
			Size = UDim2.fromOffset(2, 2),
			AnchorPoint = center / 2,
		})
	end
	local slices = bodySlices(samples, pivots)
	local paintBody, bodyTop, spareStrips = bodyPainter(model, slices)
	local leftShoulder = marker(segments[1], "LeftShoulder", leftSocket - pivots[1])
	local rightShoulder = marker(segments[1], "RightShoulder", rightSocket - pivots[1])
	local wings = {
		{
			layer = leftWing,
			art = artPose(wingRows, leftSocket),
			reach = leftReach,
			shoulder = leftShoulder,
			offset = leftSocket - pivots[1],
			side = -1,
		},
		{
			layer = rightWing,
			art = artPose(mirrored, rightSocket),
			reach = rightReach,
			shoulder = rightShoulder,
			offset = rightSocket - pivots[1],
			side = 1,
		},
	}
	marker(segments[SEGMENTS], "Fluke", joints[#joints] - pivots[SEGMENTS])

	local face = Plumage.grid(WIDTH, HEIGHT)
	Plumage.stamp(face, 21, 4, HEAD)
	Plumage.outline(face, INK)
	local head = Screen.frame(model, {
		Name = "Head",
		ZIndex = 3,
		Size = UDim2.fromOffset(2, 2),
		AnchorPoint = center / 2,
	})
	-- The hinge follows the body. The artwork corrects for the remaining idle roll in screen space.
	local faceRows = Plumage.rows(face)
	local headPose = artPose(faceRows, joints[1])
	local headArt = hinged(faceRows, joints[1], "HeadArt")
	headArt.Position = UDim2.fromOffset(center.X, center.Y)
	headArt.Parent = head
	local glints: { Frame } = {}
	for i, cell in { Vector2.new(21.5, 3.5), Vector2.new(38.5, 3.5) } do
		local at = toPixels(cell) - joints[1] + center
		for _, corner in { Vector2.new(-3, 0), Vector2.new(0, -3), Vector2.new(3, 0), Vector2.new(0, 3) } do
			local points = headPose.points
			points[#points + 1] = at - center + corner
		end
		glints[i] = Screen.frame(headArt, {
			Name = "HornGlint",
			AnchorPoint = center / 2,
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = UDim2.fromOffset(4, 4),
			Rotation = 45,
			BackgroundColor3 = PALETTE.y,
			BackgroundTransparency = 1,
			ZIndex = 3,
		})
	end

	local posedJoints: { Vector2 } = {}
	local renderedJoints: { Vector2 } = {}
	local idleJoints: { Vector2 } = {}
	local landingHead = Vector2.zero
	local landingAngles: { number } = {}
	local landingTurns: { number } = {}
	local landingLengths: { number } = {}
	local segmentAngles: { number } = {}
	local visibleHeadAngle = 0

	local function poseLayer(layer: Frame, at: Vector2, angle: number, zoom: number?)
		-- Keep fractional socket positions in the anchor of the two-pixel pivot.
		local pixel = Vector2.new(math.round(at.X), math.round(at.Y))
		layer.Position = UDim2.fromOffset(pixel.X, pixel.Y)
		layer.AnchorPoint = (center + (pixel - at) / (zoom or 1)) / 2
		layer.Rotation = math.deg(angle)
	end

	local function poseCoil(wave: number, amplitude: number)
		local previous = Vector2.zero
		-- Move each original span as a unit in idle so its extra slice keeps the same pixel-art pose.
		for knot, travel in idleDistance do
			local i = (knot - 1) * SLICES_PER_SPAN + 1
			local joint = joints[i]
			local s = travel / idleDistance[#idleDistance]
			local curve = math.sin(TAU * 1.15 * s - wave)
			local coiled = joint + IDLE_AXIS * amplitude * (1 + 0.45 * s) * curve
			if i == 1 then
				idleJoints[i] = coiled + IDLE_AXIS * (0.4 * amplitude * math.sin(wave))
			else
				local first = i - SLICES_PER_SPAN
				local chord = coiled - previous
				local rest = joint - joints[first]
				local turn = signedAngle(rest, chord)
				for j = first + 1, i do
					idleJoints[j] = idleJoints[first] + rotate(joints[j] - joints[first], turn)
				end
			end
			previous = coiled
		end
	end

	local function seedLanding()
		landingHead = posedJoints[1]
		for i = 2, #joints do
			local chord = posedJoints[i] - posedJoints[i - 1]
			local idleChord = idleJoints[i] - idleJoints[i - 1]
			local idleAngle = math.atan2(idleChord.Y, idleChord.X)
			local angle = if chord.Magnitude > 1e-4 then math.atan2(chord.Y, chord.X) else idleAngle
			landingAngles[i], landingLengths[i] = angle, chord.Magnitude
			landingTurns[i] = wrap(idleAngle - angle)
		end
	end

	local function poseLanding(mix: number)
		posedJoints[1] = idleJoints[1]:Lerp(landingHead, mix)
		for i = 2, #joints do
			local idleChord = idleJoints[i] - idleJoints[i - 1]
			local idleAngle = math.atan2(idleChord.Y, idleChord.X)
			local start, turn = landingAngles[i], landingTurns[i]
			-- Blend angles and lengths so opposing links can fold without collapsing between their pivots.
			local idleSway = wrap(idleAngle - start - turn)
			local angle = start + (turn + idleSway) * (1 - mix)
			local length = landingLengths[i] * mix + idleChord.Magnitude * (1 - mix)
			posedJoints[i] = posedJoints[i - 1] + Vector2.new(math.cos(angle), math.sin(angle)) * length
		end
	end

	local function poseLayers(
		wave: number,
		amplitude: number,
		strength: number,
		pathWeight: number,
		heading: number,
		bank: number,
		phase: number,
		strokeWeight: number,
		climb: number,
		rotationStep: number
	)
		local still = amplitude == 0
		local neck, tilt = pivots[1], 0
		renderedJoints[1] = posedJoints[1]
		for i, segment in segments do
			local a, b = posedJoints[i], posedJoints[i + 1]
			local rest, chord = joints[i + 1] - joints[i], b - a
			local length = chord.Magnitude
			local angle = segmentAngles[i] or 0
			if length > 1e-4 then
				local raw = signedAngle(rest, chord)
				if rotationStep > 0 then
					local s = distance[i] / distance[#joints]
					local response = ROTATION_NECK + (ROTATION_TAIL - ROTATION_NECK) * s
					angle += wrap(raw - angle) * (1 - math.exp(-rotationStep / response))
				else
					angle = raw
				end
			end
			segmentAngles[i] = angle
			-- Rebuild the visible joints from the filtered angles so neighboring slices share a seam.
			local first = renderedJoints[i]
			local last = first + rotate(rest, angle) * (length / (distance[i + 1] - distance[i]))
			renderedJoints[i + 1] = last
			local midpoint = (first + last) * 0.5
				+ rotate(pivots[i] - (joints[i] + joints[i + 1]) * 0.5, angle)
			poseLayer(segment, midpoint, angle)
			slices[i].at, slices[i].angle = midpoint, angle
			if i == 1 then
				neck, tilt = midpoint, angle
			end
		end
		paintBody()

		local idleAngle = tilt + math.rad(amplitude * math.sin(wave) * 0.40)
		local headAt = posedJoints[1]
		local headAngle = idleAngle + wrap(heading - idleAngle) * pathWeight
		visibleHeadAngle = headAngle
		headPose.at, headPose.angle = headAt, headAngle
		poseLayer(head, headAt, tilt)
		headArt.Rotation = math.deg(wrap(headAngle - tilt))
		local wingBank = headAngle + math.rad(bank)
		local idleSweep = if still then 0 else (7 + 20 * strength) * math.sin(wave)
		local beat = if still then 0 else strokeWeight * math.cos(2 * phase)
		local swimSweep = 14 + 20 * beat
		local sweep = math.rad(idleSweep * (1 - pathWeight) + swimSweep * pathWeight)
		-- The rigid wing roots follow the cheeks and remain attached to their neck markers.
		local headBase = headAt + rotate(Vector2.new(0, -9), headAngle)
		local reach = 0.22 * beat * pathWeight
		for _, wing in wings do
			local socket = headBase + rotate(Vector2.new(wing.side * 9, 0), headAngle)
			local offset = wing.offset:Lerp(rotate(socket - neck, -tilt), pathWeight)
			local pixel = Vector2.new(math.round(offset.X), math.round(offset.Y))
			wing.shoulder.Position = UDim2.fromOffset(pixel.X + center.X, pixel.Y + center.Y)
			local zoom = 1 + wing.side * reach
			wing.reach.Scale = zoom
			local at, angle = neck + rotate(pixel, tilt), wingBank - wing.side * sweep
			wing.art.at, wing.art.angle, wing.art.zoom = at, angle, zoom
			poseLayer(wing.layer, at, angle, zoom)
		end
		for i, glint in glints do
			glint.BackgroundTransparency = if still
				then 1
				else 1 - (0.65 + 0.35 * climb) * (0.55 + 0.45 * math.sin(wave + i * 1.7))
		end
		model:SetAttribute("PrimeBank", bank)
		model:SetAttribute("PrimeExtension", climb)
	end

	-- Lengths increase from the oldest point to the head, including across ring wraparound.
	local trailPoints: { Vector2 } = table.create(TRAIL_CAPACITY)
	local trailLengths: { number } = table.create(TRAIL_CAPACITY)
	local coilDistance: { number } = {}
	local coilBends: { number } = {}
	local coilOffsets: { Vector2 } = {}
	local trailHead, trailCount = 0, 0
	local seededLength, pathLength = 0, 0
	local lastTrailPoint = Vector2.zero
	local function pushTrail(point: Vector2, length: number)
		trailHead = trailHead % TRAIL_CAPACITY + 1
		trailPoints[trailHead], trailLengths[trailHead] = point, length
		trailCount = math.min(trailCount + 1, TRAIL_CAPACITY)
	end

	local function seedTrail(angle: number)
		trailHead, trailCount = 0, 0
		coilDistance[1] = 0
		local seedHead = renderedJoints[1]
		local previousAngle = 0
		for i = 2, #joints do
			local chord = renderedJoints[i] - renderedJoints[i - 1]
			local rest = joints[i] - joints[i - 1]
			if chord.Magnitude > 1e-4 then
				segmentAngles[i - 1] = signedAngle(rest, chord)
			end
			local heading = math.atan2(chord.Y, chord.X)
			coilDistance[i] = coilDistance[i - 1] + chord.Magnitude
			coilBends[i] = math.abs(wrap(heading - previousAngle))
			coilOffsets[i] = rotate(renderedJoints[i] - seedHead, angle)
			previousAngle = heading
		end
		seededLength = coilDistance[#joints]
		local behind = rotate(renderedJoints[#joints], angle)
		pushTrail(behind, 0)
		for i = #joints - 1, 1, -1 do
			local ahead = rotate(renderedJoints[i], angle)
			local span = coilDistance[i + 1] - coilDistance[i]
			if span > 0 then
				local steps = math.ceil(span / TRAIL_STEP)
				local endLength = seededLength - coilDistance[i]
				for j = 1, steps do
					local u = j / steps
					pushTrail(behind:Lerp(ahead, u), endLength - span * (1 - u))
				end
			end
			behind = ahead
		end
		lastTrailPoint, pathLength = behind, seededLength
	end

	local function recordTrail(point: Vector2)
		local delta = point - lastTrailPoint
		local travel = delta.Magnitude
		if travel == 0 then
			return
		end
		local length = pathLength + travel
		local sampleLength = trailLengths[trailHead] + TRAIL_STEP
		while sampleLength <= length do
			pushTrail(lastTrailPoint + delta * ((sampleLength - pathLength) / travel), sampleLength)
			sampleLength += TRAIL_STEP
		end
		lastTrailPoint, pathLength = point, length
	end

	local function followTrail(point: Vector2, camera: Vector2, angle: number, climb: number): number
		posedJoints[1] = rotate(point - camera, -angle)
		-- Walk the ring once from the head. The current point participates even between stored samples.
		local index, remaining = trailHead, trailCount
		local ahead, aheadLength = point, pathLength
		local newer, newerLength = ahead, aheadLength
		local travel = pathLength - seededLength
		local extra = distance[#joints] * EXTENDED_SPACING - seededLength
		local spread = if extra > 0 then math.min(climb, travel / extra) else climb
		for i = 2, #joints do
			local fromHead = coilDistance[i] + (distance[i] * EXTENDED_SPACING - coilDistance[i]) * spread
			local goal = pathLength - fromHead
			while remaining > 1 and trailLengths[index] > goal do
				newer, newerLength = ahead, aheadLength
				ahead, aheadLength = trailPoints[index], trailLengths[index]
				index = (index - 2) % TRAIL_CAPACITY + 1
				remaining -= 1
			end
			local behind, behindLength = trailPoints[index], trailLengths[index]
			local span = aheadLength - behindLength
			local sample = behind
			if span > 1e-4 then
				local olderIndex = if remaining > 1 then (index - 2) % TRAIL_CAPACITY + 1 else index
				local older, olderLength = trailPoints[olderIndex], trailLengths[olderIndex]
				-- Catmull-Rom tangents use arc-distance knots for the unequal samples at the seed and head.
				local enter = (ahead - older) * (span / (aheadLength - olderLength))
				local leave = (newer - behind) * (span / (newerLength - behindLength))
				local u = math.clamp((goal - behindLength) / span, 0, 1)
				sample = behind:Lerp(ahead, smoothstep(u)) + (enter * (1 - u) - leave * u) * (u * (1 - u))
			end
			-- Start from the visible coil and hand the links to the trail from neck to fluke.
			local blend = smoothstep(travel / (TRAIL_BLEND + 0.25 * distance[i]))
			posedJoints[i] = rotate((point + coilOffsets[i]):Lerp(sample, blend) - camera, -angle)
		end
		return spread
	end

	local function smoothTrail(spread: number)
		local travel = pathLength - seededLength
		for pass = 1, 3 do
			local before, behind = posedJoints[1], posedJoints[1]
			local previousTarget = behind
			local rest = joints[2] - joints[1]
			local lastAngle = math.atan2(rest.Y, rest.X)
			for i = 2, #joints do
				local point = posedJoints[i]
				-- Let the seeded coil leave the perch before fully enforcing the swimming curvature.
				local response = smoothstep(travel / (13 + 0.42 * distance[i]))
				local target = point
				if pass < 3 then
					local ahead = posedJoints[i + 1] or point + (behind - before)
					target = point:Lerp((behind + ahead) * 0.5, 0.38 * response)
				end
				local pivot = posedJoints[i - 1]
				local chord = target - previousTarget
				local linkAngle = if chord.Magnitude > 1e-4 then math.atan2(chord.Y, chord.X) else lastAngle
				if pass == 3 and i > 2 then
					local s = (i - 3) / (#joints - 3)
					local limit = BEND_NECK + (BEND_TAIL - BEND_NECK) * s
					limit += math.max(coilBends[i] - limit, 0) * (1 - response)
					linkAngle = lastAngle + math.clamp(wrap(linkAngle - lastAngle), -limit, limit)
				end
				local coil = coilDistance[i] - coilDistance[i - 1]
				local extended = (distance[i] - distance[i - 1]) * EXTENDED_SPACING
				posedJoints[i] = pivot
					+ Vector2.new(math.cos(linkAngle), math.sin(linkAngle))
						* (coil + (extended - coil) * spread)
				before, behind, lastAngle = behind, point, linkAngle
				previousTarget = target
			end
		end
	end

	-- The cloud climb (PrimeFlight) places the joints itself: no trail and no lag, and whatever is in a cloud is hidden.
	local function poseFlight(pose: PrimeFlight.Pose, wave: number, amplitude: number)
		local wind = pose.wind or 0
		if pose.wind then
			poseCoil(wave, amplitude * (1 - wind))
		end
		local body = distance[#joints]
		local neck, tilt = pivots[1], 0
		for i = 1, #joints do
			posedJoints[i] = if pose.joints
				then pose.joints[i]
				else idleJoints[i] + PrimeFlight.WIND_BACK * (wind * (1 - distance[i] / body))
		end
		for i, segment in segments do
			local a, b = posedJoints[i] :: Vector2?, posedJoints[i + 1] :: Vector2?
			local slice = slices[i]
			slice.hidden = not (a and b)
			if a and b then
				local chord = b - a
				local angle = if chord.Magnitude > 1e-4
					then signedAngle(joints[i + 1] - joints[i], chord)
					else segmentAngles[i] or 0
				segmentAngles[i] = angle
				local midpoint = (a + b) * 0.5 + rotate(pivots[i] - (joints[i] + joints[i + 1]) * 0.5, angle)
				poseLayer(segment, midpoint, angle)
				slice.at, slice.angle = midpoint, angle
				if i == 1 then
					neck, tilt = midpoint, angle
				end
			end
		end
		paintBody()

		local headAt = posedJoints[1] :: Vector2?
		local shown = pose.head ~= false and headAt ~= nil and not slices[1].hidden
		head.Visible, leftWing.Visible, rightWing.Visible = shown, shown, shown
		if not shown or not headAt then
			return
		end
		local swim, beat, fold = pose.swim or 0, pose.beat or 0, pose.fold or 0
		local idleAngle = tilt + math.rad(0.4 * amplitude * (1 - wind) * math.sin(wave))
		local headAngle = idleAngle + wrap((pose.heading or 0) - idleAngle) * swim
		visibleHeadAngle = headAngle
		headPose.at, headPose.angle = headAt, headAngle
		poseLayer(head, headAt, tilt)
		headArt.Rotation = math.deg(wrap(headAngle - tilt))
		local headBase = headAt + rotate(Vector2.new(0, -9), headAngle)
		-- Wide slow strokes in the open, folded flat against the neck for a dive.
		local stroke = (14 + 22 * beat) * (1 - fold) - 68 * fold
		local sweep = math.rad(7 * math.sin(wave) * (1 - swim) + stroke * swim)
		local zoom = (1 + 0.1 * beat * swim) * (1 - fold) + 0.68 * fold
		for _, wing in wings do
			local socket = headBase + rotate(Vector2.new(wing.side * 9, 0), headAngle)
			local offset = wing.offset:Lerp(rotate(socket - neck, -tilt), swim)
			wing.shoulder.Position = UDim2.fromOffset(offset.X + center.X, offset.Y + center.Y)
			wing.reach.Scale = zoom
			local at, angle = neck + rotate(offset, tilt), headAngle - wing.side * sweep
			wing.art.at, wing.art.angle, wing.art.zoom = at, angle, zoom
			poseLayer(wing.layer, at, angle, zoom)
		end
		for i, glint in glints do
			glint.BackgroundTransparency = 1 - 0.65 * (0.55 + 0.45 * math.sin(wave + i * 1.7))
		end
	end

	poseCoil(0, 0)
	for i, joint in idleJoints do
		posedJoints[i] = joint
	end
	poseLayers(0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

	local idleWave, lastClock = 0, 0
	local extension, extensionVelocity = 0, 0
	local bank, bankRate, easedBank = 0, 0, 0
	local startRootX, startHead = 0, Vector2.zero
	local heading, phase, strokeWeight, pathWeight = 0, 0, 0, 0
	local startProgress, previousSwimProgress, laneOffset = 0, 0, 0
	local startWeight, fallbackAge = 0, 0
	local bob, flightBob = 0, 0
	local landingTime, landingExtension, landingWeight = 0, 0, 0
	local landing = false
	local bodyFlight = { model = model, crouch = 0, rise = 0, pitch = 0, stopPitch = 0 }
	local stage = parent.Parent
	local timedRoot = if stage then stage.Parent else nil
	local hudShift = 0
	local driver: PrimeFlight.Rig = { joints = joints, distance = distance, pose = nil }
	PrimeFlight.rigs[model] = driver
	-- 0 as a cloud climb lands, then the coil breathes in over CALM seconds.
	local calm, flown = 1, false
	local function frameClimb(root: Vector2?, angle: number, scale: number, step: number)
		local required = 0
		if root and timedRoot and timedRoot:IsA("GuiObject") and timedRoot.Name == "Mascot" then
			local bottom = hudBottom(timedRoot)
			if bottom then
				local axis = Vector2.new(math.sin(angle), math.cos(angle))
				local top = bodyTop(axis)
				for _, art in { headPose, wings[1].art, wings[2].art } do
					local origin = art.at:Dot(axis)
					local direction = rotate(axis, -art.angle) * art.zoom
					for _, point in art.points do
						top = math.min(top, origin + point:Dot(direction))
					end
				end
				local rootZoom = timedRoot:FindFirstChildOfClass("UIScale")
				local stageZoom = if stage then stage:FindFirstChildOfClass("UIScale") else nil
				local rootScale = if rootZoom then rootZoom.Scale else 1
				local stageScale = if stageZoom then stageZoom.Scale else 1
				local y = root.Y
					+ (if stage and stage:IsA("GuiObject") then stage.Position.Y.Offset * rootScale else 0)
				if parent:IsA("GuiObject") then
					y += parent.Position.Y.Offset * rootScale * stageScale
				end
				local topY = y + (top + bob * axis.Y) * scale
				if topY < bottom + HUD_CLEARANCE + 1 then
					required = math.ceil((bottom + HUD_CLEARANCE + 1 - topY) / scale)
				end
			end
		end
		hudShift = math.max(required, hudShift * math.exp(-12 * step))
		local offset = rotate(Vector2.new(0, hudShift), -angle)
		model.Position = UDim2.fromOffset(math.round(offset.X), bob + math.round(offset.Y))
	end

	local advance = Pixel.motion(function(_t, _energy, _flinch, lift, _brake, flight, clock)
		if clock == 0 then
			hudShift = 0
			trailHead, trailCount, fallbackAge = 0, 0, 0
			landing, pathWeight, previousSwimProgress = false, 0, 0
			extension, extensionVelocity, idleWave, bob = lift, 0, 0, 0
			bank, bankRate, easedBank = 0, 0, 0
			model.Position = UDim2.fromOffset(0, 0)
			for i, joint in joints do
				posedJoints[i] = joint:Lerp(joints[1] + Vector2.new(4, -23 + distance[i]), lift)
			end
			poseLayers(0, 0, 0, lift, 0, 0, 0, 0, extension, 0)
			return
		end
		local dt = clock - lastClock
		if dt <= 0 then
			return
		end
		lastClock = clock
		local step = math.min(dt, 1 / 15)
		local pose = driver.pose
		if pose then
			idleWave += step * TAU * 0.5
			if not flown then
				flown = true
				spareStrips(FLIGHT_STRIPS)
				trailHead, trailCount, landing = 0, 0, false
				extension, extensionVelocity, pathWeight, hudShift = 0, 0, 0, 0
				bank, bankRate, easedBank = 0, 0, 0
				model:SetAttribute("PrimeBank", 0)
				-- The wake's own stardust rides with the rig; PrimeClouds leaves it behind in the sky instead.
				model:SetAttribute("PrimeExtension", 0)
			end
			local lean = pose.wind
			bob = if lean then math.round(math.sin(clock * 1.6) * 2.5 * (1 - lean)) else 0
			flightBob = bob
			model.Position = UDim2.fromOffset(0, bob)
			poseFlight(pose, idleWave, if lean then 3.2 * smoothstep(calm) else 0)
			if not lean then
				calm = 0
			end
			return
		elseif flown then
			flown = false
			head.Visible, leftWing.Visible, rightWing.Visible = true, true, true
			for _, slice in slices do
				slice.hidden = false
			end
		end
		calm = math.min(1, calm + step / CALM)
		local ease = smoothstep(calm)
		local progress = model:GetAttribute("PrimeProgress")
		local path = model:GetAttribute("PrimePathProgress")
		local root = model:GetAttribute("PrimeRootPosition")
		local pathProgress = if typeof(path) == "number" then path else nil
		if typeof(root) ~= "Vector2" then
			-- Standalone rigs can use Pixel's flight pose without a timed Mascot controller.
			if flight and lift > 0.003 then
				pathProgress = if typeof(progress) == "number" then progress else math.min(fallbackAge / 4, 1)
				fallbackAge += step
			else
				fallbackAge = 0
			end
		end
		local target = 0
		if pathProgress then
			if typeof(progress) == "number" then
				-- Ramp early enough for the spring to reach full length near the top.
				local u = math.clamp(progress / 0.82, 0, 1)
				local envelope = model:GetAttribute("PrimeLift")
				target = u ^ 3 * (u * (6 * u - 15) + 10)
				if progress < 0.25 and typeof(envelope) == "number" then
					target = math.min(target, math.clamp(envelope, 0, 1))
				end
			else
				target = math.clamp(lift, 0, 1)
			end
		end

		local justLanded = pathProgress == nil and trailCount > 0
		local previousExtension = extension
		local duration = model:GetAttribute("PrimeAscentSeconds")
		local omega = if typeof(duration) == "number" and duration > 0
			then math.clamp(UNCOIL_OMEGA * 3 / duration, UNCOIL_OMEGA, 2 * UNCOIL_OMEGA)
			else UNCOIL_OMEGA
		local extensionGap = extension - target
		local extensionCarry = extensionVelocity + omega * extensionGap
		local extensionDecay = math.exp(-omega * step)
		local maxChange = UNCOIL_SPEED * step
		local nextExtension = target + (extensionGap + extensionCarry * step) * extensionDecay
		local climb =
			math.clamp(extension + math.clamp(nextExtension - extension, -maxChange, maxChange), 0, 1)
		extensionVelocity = math.clamp(
			(extensionVelocity - omega * extensionCarry * step) * extensionDecay,
			-UNCOIL_SPEED,
			UNCOIL_SPEED
		)
		if
			(target == 0 or target == 1)
			and math.abs(target - climb) < 0.001
			and math.abs(target - extension) <= maxChange
		then
			climb, extensionVelocity = target, 0
		end
		extension = climb

		local strength = math.clamp(if flight then flight.power else lift, 0, 1)
		local idleStrength = if flight then 0 else strength
		local amplitude = (3.2 + 3.8 * idleStrength) * ease
		idleWave += step * TAU * (0.5 + 0.9 * idleStrength)
		local idleBob = math.round(math.sin(clock * 1.6) * 2.5 * ease)
		local rotation, screenScale = 0, 1
		local ancestor: Instance? = model
		while ancestor and ancestor:IsA("GuiObject") do
			rotation += ancestor.Rotation
			local zoom = ancestor:FindFirstChildOfClass("UIScale")
			screenScale *= if zoom then zoom.Scale else 1
			ancestor = ancestor.Parent
		end
		local angle = wrap(math.rad(rotation))
		local targetBank = 0
		local rotationStep = 0

		if pathProgress then
			local rootPosition = if typeof(root) == "Vector2" then root else Vector2.zero
			local scale = math.max(screenScale, 0.01)
			if trailCount == 0 or (pathProgress == 0 and (startProgress > 0 or previousSwimProgress > 0)) then
				seedTrail(angle)
				startRootX, startHead = rootPosition.X, trailPoints[trailHead]
				local perch = if typeof(root) == "Vector2"
						and timedRoot
						and timedRoot:IsA("GuiObject")
						and timedRoot.Name == "Mascot"
					then timedRoot.Position.X.Offset / scale
					else 0
				laneOffset = startHead.X + perch
				startProgress, previousSwimProgress = pathProgress, 0
				heading = visibleHeadAngle + angle
				startWeight, flightBob = pathWeight, bob
				landing = false
				-- The seed is the last rendered coil, including its idle phase and wing pose.
				model:SetAttribute("PrimeExtension", extension)
				frameClimb(if typeof(root) == "Vector2" then root else nil, angle, scale, step)
				return
			end
			-- A rig revealed during ascent starts from its visible pose and still arrives at the same time.
			local swimProgress = math.clamp(
				(pathProgress - startProgress) / math.max(1 - startProgress, 1e-4),
				previousSwimProgress,
				1
			)
			local span = swimProgress - previousSwimProgress
			local steps = math.ceil(span / TRAIL_PROGRESS_STEP)
			for i = 1, steps - 1 do
				local sample = swimPath(previousSwimProgress + span * (i / steps), startHead, laneOffset)
				recordTrail(sample)
			end
			local point, velocity, forward, swimPhase, swimWeight =
				swimPath(swimProgress, startHead, laneOffset)
			recordTrail(point)
			-- Keep the lane centred and the trail rising while the root carries the rig down to centre stage.
			local camera = Vector2.new((rootPosition.X - startRootX) / scale, -forward)
			local spread = followTrail(point, camera, angle, climb)
			smoothTrail(spread)
			local speed = velocity.Magnitude
			if speed > 1e-4 then
				heading = followAngle(
					heading,
					math.atan2(velocity.Y, velocity.X) + math.pi / 2,
					HEAD_TURN_SPEED * step
				)
				targetBank = math.clamp(24 * velocity.X / speed, -21, 21)
			end
			rotationStep = step
			previousSwimProgress = swimProgress
			phase, strokeWeight = swimPhase, swimWeight
			pathWeight = startWeight + (1 - startWeight) * smoothstep(swimProgress / 0.08)
			bob = flightBob
		else
			poseCoil(idleWave, amplitude)
			if justLanded then
				seedLanding()
				trailHead, trailCount = 0, 0
				landingTime, landingExtension, landingWeight = 0, previousExtension, pathWeight
				landing = true
			end
			local mix = 0
			if landing then
				-- The same damped response also settles an early cancel with very little extension.
				local t = omega * landingTime
				mix = math.clamp(
					math.max(climb / math.max(landingExtension, 0.001), (1 + t) * math.exp(-t)),
					0,
					1
				)
				landingTime += step
				if mix < 0.003 then
					mix, landing = 0, false
				end
			end
			if landing then
				poseLanding(mix)
				rotationStep = step / mix
			else
				for i, joint in idleJoints do
					posedJoints[i] = joint
				end
			end
			pathWeight = landingWeight * mix
			bob = math.round(idleBob + (flightBob - idleBob) * mix)
		end

		-- Critically damp the wing bank from the same tangent that aims the head.
		local gap = bank - targetBank
		local carry = bankRate + BANK_OMEGA * gap
		local decay = math.exp(-BANK_OMEGA * step)
		bank = targetBank + (gap + carry * step) * decay
		bankRate = (bankRate - BANK_OMEGA * carry * step) * decay
		easedBank += math.clamp(bank * pathWeight - easedBank, -150 * step, 150 * step)
		poseLayers(
			idleWave,
			amplitude,
			strength,
			pathWeight,
			heading - angle,
			easedBank,
			phase,
			strokeWeight,
			climb,
			rotationStep
		)
		frameClimb(if pathProgress and typeof(root) == "Vector2" then root else nil, angle, screenScale, step)
	end, bodyFlight)
	return model, function(dt, state)
		if dt >= 0 and dt < math.huge then
			advance(dt, state)
		end
	end
end
