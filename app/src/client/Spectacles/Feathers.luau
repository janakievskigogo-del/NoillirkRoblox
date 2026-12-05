--!strict
local Screen = require(script.Parent.Parent.Screen)
local Plumage = require(script.Parent.Parent.Mascots.Plumage)
local Kit = require(script.Parent.Kit)

local Feathers = {}
local INK = Color3.fromHex("#0B101B")
local WHITE = Color3.new(1, 1, 1)
local MAX_RUNS = 10

export type Palette = { core: Color3, mid: Color3, tip: Color3, quill: Color3, outline: Color3? }
type Motif = "sheen" | "gold" | "prism"
export type WingOptions = {
	span: number,
	rows: number?,
	side: number,
	palette: Palette,
	secondary: Palette?,
	primary: Palette?,
	glow: number?,
	tattered: boolean?,
	barred: boolean?,
	motif: Motif?,
	slender: boolean?,
	sharp: boolean?,
}
type InsectOptions = {
	side: number,
	length: number,
	width: number,
	color: Color3,
	vein: Color3,
	pattern: string?,
	cell: number?,
}
type Feather = { root: Frame, reach: number }
export type Wing = {
	shoulder: Frame,
	wrist: Frame,
	primaries: { Feather },
	connected: boolean,
	side: number,
	tip: Frame,
	membrane: { Frame }?,
}

local function block(
	parent: Frame,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	alpha: number
): Frame
	return Screen.frame(parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color,
		BackgroundTransparency = alpha,
	})
end

local function changesAt(colors: { Color3 }, alphas: { number }?, i: number): boolean
	return colors[i] ~= colors[i - 1] or (alphas ~= nil and alphas[i] ~= alphas[i - 1])
end

local function paintBand(
	frame: Frame,
	colors: { Color3 },
	first: number,
	last: number,
	side: number,
	alphas: { number }?
)
	local width = last - first + 1
	local colorKeys = { ColorSequenceKeypoint.new(0, colors[first]) }
	local alphaKeys = if alphas then { NumberSequenceKeypoint.new(0, alphas[first]) } else nil
	for i = first + 1, last do
		if changesAt(colors, alphas, i) then
			local u = (i - first) / width
			table.insert(colorKeys, ColorSequenceKeypoint.new(u - 0.001, colors[i - 1]))
			table.insert(colorKeys, ColorSequenceKeypoint.new(u, colors[i]))
			if alphas and alphaKeys then
				table.insert(alphaKeys, NumberSequenceKeypoint.new(u - 0.001, alphas[i - 1]))
				table.insert(alphaKeys, NumberSequenceKeypoint.new(u, alphas[i]))
			end
		end
	end
	if #colorKeys == 1 and not alphas then
		frame.BackgroundColor3 = colors[first]
		return
	end
	table.insert(colorKeys, ColorSequenceKeypoint.new(1, colors[last]))
	assert(#colorKeys <= 2 * MAX_RUNS, "Wing scanline exceeds the ColorSequence keypoint limit")
	local gradient = Kit.gradient(frame, colors[first], colors[last], if side > 0 then 0 else 180)
	gradient.Color = ColorSequence.new(colorKeys)
	if alphas and alphaKeys then
		table.insert(alphaKeys, NumberSequenceKeypoint.new(1, alphas[last]))
		gradient.Transparency = NumberSequence.new(alphaKeys)
	end
end

local function paintScanline(
	parent: Frame,
	x: number,
	y: number,
	height: number,
	cell: number,
	side: number,
	alpha: number,
	colors: { Color3 },
	alphas: { number }?
): Frame
	local firstFrame: Frame? = nil
	local first = 1
	while first <= #colors do
		local stop, runs = first + 1, 1
		while stop <= #colors do
			if changesAt(colors, alphas, stop) then
				if runs == MAX_RUNS then
					break
				end
				runs += 1
			end
			stop += 1
		end
		local left = if side > 0 then x + (first - 1) * cell else -x - (stop - 1) * cell
		local fill = block(parent, left, y, (stop - first) * cell, height, WHITE, alpha)
		fill.Name = "WingScanline"
		fill.ZIndex += 1
		paintBand(fill, colors, first, stop - 1, side, alphas)
		firstFrame = firstFrame or fill
		first = stop
	end
	return assert(firstFrame, "Cannot paint an empty wing scanline")
end

-- Draw the outline behind all fill runs. The grid controls the steps in the silhouette,
-- while the outline extends by exactly one pixel around each step.
local function raster(
	parent: Frame,
	side: number,
	cell: number,
	columns: number,
	radius: number,
	palette: { Color3 },
	outline: Color3,
	alpha: number,
	sample: (number, number) -> number
)
	local fills: { { y: number, first: number, colors: { Color3 } } } = {}
	for y = -radius, radius do
		local first = 0
		local colors: { Color3 } = {}
		for x = 0, columns do
			local tint = if x < columns then sample(x, y) else 0
			if tint ~= 0 then
				if #colors == 0 then
					first = x
				end
				table.insert(colors, palette[tint])
			elseif #colors > 0 then
				local left = if side > 0 then first * cell else -x * cell
				block(parent, left - 1, y * cell - 1, #colors * cell + 2, cell + 2, outline, alpha)
				table.insert(fills, { y = y, first = first, colors = colors })
				colors = {}
			end
		end
	end
	for _, run in fills do
		paintScanline(parent, run.first * cell, run.y * cell, cell, cell, side, alpha, run.colors)
	end
end

local function joint(parent: Instance, x: number, y: number): Frame
	return Kit.group(parent, math.round(x), math.round(y))
end

-- Retain the original traced silhouette for Bone Dragon's finger bones and skin.
local BONE_ROWS = {
	"............###",
	"...........####",
	".........#####.",
	".......#######.",
	"......########.",
	"......########.",
	".....#########.",
	".....#########.",
	"...##########..",
	".###########...",
	"#############..",
	"#############..",
	"############...",
	".#########.....",
	"..#######......",
	"...#####.......",
}
local TIP_ROWS = { 1, 5, 8, 11, 12, 16 }
local RIB_TIPS = { 14.5, 13.5, 13.4, 12.5, 10.1, 6.2 }
local WING_WIDTH, ROOT_ROW = 15, 11
local BONE = Color3.fromHex("#EDE6D6")
local BONE_SHADE = Color3.fromHex("#B8AE9A")
local TEAL = Color3.fromHex("#5EEAD4")
local TEAL_SHADOW = TEAL:Lerp(Color3.fromHex("#0F766E"), 0.22)

type BoneOptions = { span: number, side: number, glow: number? }

local function wingRig(parent: Instance, x: number, y: number, side: number, span: number): Wing
	local shoulder = joint(parent, x, y)
	-- A shared pivot keeps the entire traced sheet attached through wrist flex.
	local wrist = joint(shoulder, 0, 0)
	wrist.Name = "WingSurface"
	return {
		shoulder = shoulder,
		wrist = wrist,
		primaries = {},
		connected = true,
		side = side,
		tip = joint(wrist, side * span, (1 - ROOT_ROW) * span / WING_WIDTH),
	}
end

local function boneColor(x: number, y: number): (Color3, number)
	-- The short arm rises from the shoulder to the knuckle. From there the
	-- finger bones fan out along six curves, with teal skin in the gaps.
	if x <= 8 and math.abs(y - (11.6 - x * 0.73 + x * x * 0.033)) < 0.65 then
		return BONE, 0
	end
	if x > 5 and x < 8 and math.abs(y - (12.5 - x * 0.92)) < 0.65 then
		return BONE_SHADE, 0
	end
	for i, tipRow in TIP_ROWS do
		local t = (y - 8) / (tipRow - 8 + (if tipRow == 8 then 1 else 0))
		local tipX = RIB_TIPS[i]
		if i == 3 then
			if math.abs(y - (8.1 - math.sin((x - 7) / 7 * math.pi) * 0.65)) < 0.5 and x >= 7 then
				return BONE, 0
			end
		elseif t >= 0 and t <= 1 and math.abs(x - (7 + (tipX - 7) * t ^ 0.65)) < 0.67 then
			return if i % 2 == 0 then BONE_SHADE else BONE, 0
		end
	end
	return if x < 7 then TEAL_SHADOW else TEAL, 0.55
end

local function paintBone(wing: Wing, span: number)
	local unit = span / WING_WIDTH
	local rim: Frame? = nil
	for row, pattern in BONE_ROWS do
		local first, last = string.find(pattern, "#+")
		assert(first and last, "Bone wing outline is missing its fill")
		local start, stop = math.round((first - 1) * unit), math.round(last * unit)
		local width = stop - start
		local x = if wing.side > 0 then start else -stop
		local y = math.round((row - ROOT_ROW) * unit)
		local h = math.max(1, math.round((row + 1 - ROOT_ROW) * unit) - y)
		if rim and rim.Position.X.Offset == x - 1 and rim.Size.X.Offset == width + 2 then
			rim.Size += UDim2.fromOffset(0, h)
		else
			rim = block(wing.wrist, x - 1, y - 1, width + 2, h + 2, INK, 0.36)
		end
		local colors: { Color3 }, alphas: { number } = {}, {}
		for column = first, last do
			local tint, alpha = boneColor(column - 0.5, row)
			local left = math.round((column - 1) * unit)
			for _ = left + 1, math.round(column * unit) do
				table.insert(colors, tint)
				table.insert(alphas, alpha)
			end
		end
		local painted = paintScanline(wing.wrist, start, y, h, 1, wing.side, 0, colors, alphas)
		if table.find(TIP_ROWS, row) then
			table.insert(wing.primaries, { root = painted, reach = last * unit })
		end
	end
end

-- The feather tips fan out from the leading edge. Draw the pinions first, then
-- the overlapping secondaries and the shorter shoulder coverts.
local WING_COLUMNS, WING_HEIGHT, SHOULDER_ROW = 20, 21, 15
-- Each entry gives the root (x, y), tip (x, y) and feather half-width in grid cells.
local FEATHER_COURSES = {
	{
		{ 10, 8, 20.4, 0.4, 2.3 },
		{ 9, 10, 20.4, 3.8, 2.6 },
		{ 8, 12, 19.2, 7.2, 2.7 },
		{ 6.8, 13.6, 18.2, 10.5, 2.6 },
		{ 5.5, 14, 16.6, 13.7, 2.5 },
		{ 4.8, 14.8, 14.2, 16.6, 2.5 },
		{ 3.8, 15.7, 11.5, 18.8, 2.4 },
		{ 2.1, 16, 7.1, 20.5, 2.25 },
	},
	{
		{ 8.5, 7.7, 15.2, 4.5, 1.7 },
		{ 7.2, 9.1, 14.6, 7.8, 1.9 },
		{ 5.7, 10.8, 13.8, 10.4, 2 },
		{ 4, 12.3, 11.7, 13.1, 2 },
		{ 2.3, 13.9, 9.5, 15.4, 2 },
		{ 1.6, 15, 6.9, 17.8, 1.9 },
		{ 0.5, 15.5, 4.8, 18.1, 1.8 },
	},
	{
		{ 6.1, 9.6, 11.4, 7.7, 1.6 },
		{ 3.4, 12, 9.1, 11.6, 2 },
		{ 0.3, 14.2, 6.5, 14.7, 2.2 },
	},
}
local PINION_ROWS = { 1, 4, 7, 11, 15, 19 }
local GOLD_GLINT = Color3.fromHex("#FFE8A0")
local PRISM_GLINTS = { Color3.fromHex("#B8F8FF"), Color3.fromHex("#FFA9F3"), Color3.fromHex("#FFF4AC") }

type WingPixel = { color: Color3, feather: number }

local function stampFeathers(options: WingOptions): (Plumage.Grid, { [string]: WingPixel })
	local grid = Plumage.grid(WING_COLUMNS, WING_HEIGHT)
	local pixels: { [string]: WingPixel } = {}
	local root = options.palette
	local secondary = options.secondary or root
	local primary = options.primary or secondary
	local feather = 0
	for course, shapes in FEATHER_COURSES do
		local palette = if course == 1 then primary elseif course == 2 then secondary else root
		local shadow = palette.tip:Lerp(INK, 0.58)
		for index, shape in shapes do
			feather += 1
			local base = Vector2.new(shape[1], shape[2])
			local span = Vector2.new(shape[3], shape[4]) - base
			local body = palette.mid:Lerp(palette.core, if index % 2 == 0 then 0.22 else 0.06)
			local heel = if course == 1
				then secondary.mid:Lerp(body, 0.55)
				elseif course == 2 then root.mid:Lerp(body, 0.65)
				else body:Lerp(shadow, 0.42)
			local tip = if course == 1
				then body:Lerp(palette.tip, if index <= 2 then 0.56 else 0.27)
				elseif course == 2 then body:Lerp(primary.mid, 0.28)
				else body:Lerp(secondary.core, 0.20)
			local ramps: { { string } } = {}
			for zone, main in { heel, body, tip } do
				local tones = {
					main:Lerp(palette.core, 0.26):Lerp(WHITE, 0.34),
					main,
					main:Lerp(shadow, 0.43),
					main:Lerp(shadow, 0.57),
				}
				local ramp: { string } = {}
				for shade, color in tones do
					local glyph = `{feather}/{zone}/{shade}`
					pixels[glyph] = { color = color, feather = feather }
					ramp[shade] = glyph
				end
				ramps[zone] = ramp
			end
			local flecks: { string } = {}
			if options.motif then
				local glints = if options.motif == "prism"
					then PRISM_GLINTS
					elseif options.motif == "gold" then { GOLD_GLINT }
					else { palette.quill:Lerp(WHITE, 0.5) }
				for i, tint in glints do
					local glyph = `{feather}/glint/{i}`
					pixels[glyph] = { color = tint, feather = feather }
					flecks[i] = glyph
				end
			end
			Plumage.feather(grid, base, span.Unit, span.Magnitude, shape[5], function(along, across, x, y)
				local ramp = ramps[if along < 0.34 then 1 elseif along < 0.73 then 2 else 3]
				if #flecks > 0 and along > 0.28 and across < 0.25 and Plumage.hash(x, y, feather) < 0.063 then
					return flecks[(feather + x) % #flecks + 1]
				end
				if options.barred and math.abs(across) < 0.66 and (along % 0.29) > 0.205 then
					return ramp[4]
				end
				local shade = if across < -0.33 then 1 elseif across > 0.30 then 3 else 2
				return ramp[shade]
			end)
		end
	end
	return grid, pixels
end

local function paintWing(wing: Wing, options: WingOptions)
	local grid, pixels = stampFeathers(options)
	local unit = options.span / WING_COLUMNS
	local depth = unit * (if options.slender then 0.90 else 1.06)
	wing.tip.Position = UDim2.fromOffset(wing.side * options.span, math.round((1 - SHOULDER_ROW) * depth))

	for row, cells in grid.cells do
		local y = math.round((row - SHOULDER_ROW) * depth)
		local height = math.max(1, math.round((row + 1 - SHOULDER_ROW) * depth) - y)
		local column = 1
		while column <= #cells do
			if cells[column] == "." then
				column += 1
				continue
			end
			local start = math.round((column - 1) * unit)
			local colors: { Color3 }, lowerEdge: { Color3 } = {}, {}
			local lastFeather, hasSeam = 0, false
			while column <= #cells and cells[column] ~= "." do
				local pixel = pixels[cells[column]]
				local below = pixels[Plumage.get(grid, column, row + 1)]
				local overlap = below ~= nil and pixel.feather > below.feather
				local left = math.round((column - 1) * unit)
				for x = left + 1, math.round(column * unit) do
					-- Pack the one-pixel seam next to each feather and along its overlap below.
					local seam = x == left + 1 and lastFeather ~= 0 and lastFeather ~= pixel.feather
					local color = if seam then INK else pixel.color
					table.insert(colors, color)
					table.insert(lowerEdge, if overlap then INK else color)
					hasSeam = hasSeam or (overlap and not seam)
				end
				lastFeather = pixel.feather
				column += 1
			end
			local width = #colors
			local left = if wing.side > 0 then start else -start - width
			local rim = block(wing.wrist, left - 1, y - 1, width + 2, height + 2, INK, 0)
			rim.Name = "WingOutline"
			local fill = paintScanline(
				wing.wrist,
				start,
				y,
				if hasSeam and height > 1 then height - 1 else height,
				1,
				wing.side,
				0,
				if hasSeam and height == 1 then lowerEdge else colors
			)
			if hasSeam and height > 1 then
				paintScanline(wing.wrist, start, y + height - 1, 1, 1, wing.side, 0, lowerEdge)
			end
			if table.find(PINION_ROWS, row) and column > #cells then
				table.insert(wing.primaries, { root = fill, reach = start + width })
			end
		end
	end
end

function Feathers.pose(wing: Wing, shoulder: number, wrist: number, lag: number): ()
	local side = wing.side
	local flex = math.clamp(lag, 0, 1)
	wing.shoulder.Rotation = side * shoulder
	wing.wrist.Rotation = side * (wrist + (if wing.connected then flex * 5 else 0))
end

function Feathers.wing(parent: Instance, x: number, y: number, options: WingOptions): Wing
	local wing = wingRig(parent, x, y, options.side, options.span)
	paintWing(wing, options)
	return wing
end

function Feathers.bone(parent: Instance, x: number, y: number, options: BoneOptions): Wing
	local wing = wingRig(parent, x, y, options.side, options.span)
	paintBone(wing, options.span)
	return wing
end

type WingFlight = { phase: number, power: number, prep: number, brake: number }

function Feathers.birdMotion(wings: { Wing }, time: number, lift: number, flight: WingFlight?)
	local cycle = (if flight then flight.phase else time * 1.55) * math.pi * 2
	local beat = (if flight then flight.power else 0.2 * time / (1 + time)) * lift
	local shoulder = 5 + 4 * math.sin(time * 3.1) * (1 - lift) - math.cos(cycle) * 24 * beat
	if flight then
		shoulder += 7 * flight.prep - 8 * flight.brake
	end
	local delayed = -math.cos(cycle - math.pi * 0.20) * beat
	for _, wing in wings do
		Feathers.pose(wing, shoulder, delayed * 7, (beat + delayed) * 0.5)
	end
end

type Bird = "GoldenEagle" | "Stork" | "Macaw" | "Owl" | "PrismOwl" | "Albatross" | "Phoenix" | "NoillirkPrime"

local function birdPalette(core: string, mid: string, tip: string, quill: string): Palette
	return {
		core = Color3.fromHex(core),
		mid = Color3.fromHex(mid),
		tip = Color3.fromHex(tip),
		quill = Color3.fromHex(quill),
	}
end

local BIRDS: {
	[Bird]: {
		span: number,
		palette: Palette,
		secondary: Palette?,
		primary: Palette?,
		barred: boolean?,
		motif: Motif?,
		slender: boolean?,
		glow: number?,
	},
} =
	{
		Phoenix = { span = 29, palette = birdPalette("#FEF08A", "#F97316", "#DC2626", "#FBBF24") },
		NoillirkPrime = {
			span = 44,
			palette = birdPalette("#F8FAFC", "#E0F2FE", "#95C7E4", "#F8FAFC"),
			secondary = birdPalette("#E0F2FE", "#38BDF8", "#24658E", "#F8FAFC"),
			primary = birdPalette("#97CFF3", "#5E76C0", "#312E81", "#E0F2FE"),
		},
		GoldenEagle = {
			span = 47,
			palette = birdPalette("#FFD88B", "#B97838", "#633823", "#FFF1C2"),
			motif = "gold",
		},
		Stork = {
			span = 53,
			palette = birdPalette("#FFF8E8", "#CFD8E7", "#657797", "#FFFFFF"),
			primary = birdPalette("#D9E2F1", "#7988A7", "#343A53", "#F5F8FF"),
		},
		Macaw = {
			span = 44,
			palette = birdPalette("#FFA07B", "#D9342D", "#8D2034", "#FFECC0"),
			secondary = birdPalette("#FFE7A0", "#F2BD42", "#B56B28", "#FFF2BD"),
			primary = birdPalette("#91D8FF", "#3C80E9", "#208B79", "#D6F0FF"),
			motif = "sheen",
		},
		Owl = { span = 32, palette = birdPalette("#F4E6C6", "#9D744D", "#574052", "#FFF2D8"), barred = true },
		PrismOwl = {
			span = 35,
			palette = birdPalette("#EDE2FF", "#A67BE6", "#66D7E7", "#F3FBFF"),
			glow = 0.52,
			motif = "prism",
		},
		Albatross = {
			span = 51,
			palette = birdPalette("#F6FBFF", "#B4C9DB", "#455771", "#FFFFFF"),
			slender = true,
		},
	}

local birdModels = setmetatable({} :: { [Instance]: { Wing }? }, { __mode = "kv" })

function Feathers.birdPair(
	parent: Instance,
	id: Bird,
	x: number,
	y: number,
	span: number?,
	model: Instance?
): { Wing }
	local look = BIRDS[id]
	local wings: { Wing } = {}
	for _, side in { -1, 1 } do
		table.insert(
			wings,
			Feathers.wing(parent, side * x, y, {
				span = span or look.span,
				side = side,
				palette = look.palette,
				secondary = look.secondary,
				primary = look.primary,
				barred = look.barred,
				motif = look.motif,
				slender = look.slender,
				glow = look.glow,
			})
		)
	end
	birdModels[model or parent] = wings
	return wings
end

function Feathers.birdSpectacle(
	ctx: Kit.Context,
	id: Bird,
	x: number,
	y: number
): ({ Wing }, Palette, (number?) -> ())
	local palette = BIRDS[id].palette
	local body = ctx.body
	local model = body and body:FindFirstChildWhichIsA("Frame")
	local mounted = model and birdModels[model]
	local wings = mounted or Feathers.birdPair(ctx.back, id, x, y)
	return wings,
		palette,
		function(_dt: number?)
			if not mounted then
				Feathers.birdMotion(wings, 0, 1, if ctx.reduceMotion() then nil else ctx)
			end
		end
end

function Feathers.insect(parent: Instance, x: number, y: number, options: InsectOptions): Wing
	local side, length, width = options.side, options.length, options.width
	local shoulder = joint(parent, x, y)
	local wrist = joint(shoulder, 0, 0)
	wrist.Name = "WingSurface"
	local pattern = options.pattern
	local shell = pattern == "shell"
	local monarch = pattern == "monarch"
	local blur = pattern == "blur"
	local opaque = monarch or shell
	local cell = options.cell or (if width >= 22 then 3 else 2)
	local columns = math.max(4, math.round(length / cell))
	local half = math.max(2, math.floor(width / (2 * cell)))
	local color, vein = options.color, options.vein
	local highlight = color:Lerp(WHITE, 0.73)
	local light = color:Lerp(WHITE, 0.28)
	local shade = if pattern == "iridescent"
		then color:Lerp(Color3.fromHex("#9A86DD"), 0.50)
		else color:Lerp(vein, 0.34)
	local deep = shade:Lerp(vein, 0.38)
	local branch = vein:Lerp(color, if monarch then 0.15 else 0.31)

	raster(
		wrist,
		side,
		cell,
		columns,
		half + 2,
		{ color, light, shade, vein, WHITE, highlight, deep, branch },
		vein,
		if opaque then 0 elseif blur then 0.81 else 0.32,
		function(px, py)
			local u = px / (columns - 1)
			local arc = math.round(math.sin(u * math.pi) * half * (if monarch then -0.38 else -0.17))
			local v = py - arc
			local shape = math.min(0.25 + u * (if monarch then 2.4 else 2.0), 1.0, (1 - u) * 3.3 + 0.16)
			local edge = math.floor(shape * half)
			if math.abs(v) > edge then
				return 0
			end
			if shell then
				for i = 1, 3 do
					local spotX = math.round((0.2 + i * 0.16) * (columns - 1))
					local spotY = if i == 2 then 2 else -1
					if math.abs(px - spotX) + math.abs(v - spotY) <= 1 then
						return 4
					end
				end
			elseif monarch and u > 0.56 and math.abs(v) == edge then
				return if px % 3 == 1 or u > 0.94 then 5 else 4
			elseif not blur and math.abs(v) < edge then
				if v == 0 then
					return 4
				end
				-- The main rib runs out from the hinge. Successive branches fork
				-- toward the rim and follow the membrane's stepped curve.
				local upper = math.round((u - 0.22) * half * 1.65)
				local lower = math.round((u - 0.39) * half * 2.05)
				local spur = math.round((u - 0.62) * half * 2.85)
				if v == -upper or v == lower or (u > 0.62 and math.abs(v) == spur) then
					return 8
				end
			end
			if u < 0.18 or (v == edge and u < 0.85) then
				return 7
			elseif v == -edge and u <= 0.86 then
				return 6
			elseif v < 0 or (v == 0 and u > 0.68) then
				return 2
			end
			return if v > 0 then 3 else 1
		end
	)
	return {
		shoulder = shoulder,
		wrist = wrist,
		primaries = {},
		connected = false,
		side = side,
		tip = joint(wrist, side * columns * cell, 0),
	}
end

local function origin(frame: GuiObject): Vector2
	return Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset)
end

-- Follow the visible wing at emission time. GUI positions alone omit ancestral rotations.
function Feathers.emitFrom(left: Wing, right: Wing): (number) -> Vector2
	local stageBody = left.shoulder:FindFirstAncestor("StageBody")
	return function(index)
		local wing = if index % 2 == 0 then left else right
		local point = origin(wing.tip) * (0.54 + index % 4 * 0.12)
		local node = wing.tip.Parent
		while node and node:IsA("GuiObject") do
			local angle = math.rad(node.Rotation)
			local c, s = math.cos(angle), math.sin(angle)
			local size = Vector2.new(node.Size.X.Offset, node.Size.Y.Offset)
			local center = size * 0.5
			local delta = point - center
			local scale = node:FindFirstChildOfClass("UIScale")
			point = origin(node)
				+ (
						Vector2.new(c * delta.X - s * delta.Y, s * delta.X + c * delta.Y)
						+ center
						- size * node.AnchorPoint
					)
					* (if scale then scale.Scale else 1)
			if node == (stageBody or wing.shoulder) then
				break
			end
			node = node.Parent
		end
		return point
	end
end

return Feathers
