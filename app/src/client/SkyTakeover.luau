--!strict
local Kit = require(script.Parent.Spectacles.Kit)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

local SkyTakeover = {}
SkyTakeover.activeLimit = 90

local color = Color3.fromHex
local gold = color("#FACC15")
local cream = color("#FEF08A")
local cyan = color("#38BDF8")
local ice = color("#BAE6FD")
local white = color("#FFFFFF")
local ink = color("#0B101B")
local center = Vector2.new(0.5, 0.5)
local tau = math.pi * 2

type Pose = (number, number, number, number, boolean, number, number, Vector2?, number?, Rect?) -> ()
type FieldPose = (number, number, number) -> ()
type Canvas = { root: CanvasGroup, moving: { GuiObject } }
type Recipe = {
	base: Color3,
	opacity: number,
	tip: Color3?,
	fadeRate: number?,
	limit: number?,
	build: (Canvas) -> Pose,
}
type Scene = {
	canvas: Canvas,
	pose: Pose,
	count: number,
	dynamicCount: number,
	fadeRate: number?,
	size: Vector2,
	anchor: Vector2?,
	ovalBottom: number?,
	stageBounds: Rect?,
	still: boolean?,
}

local function rect(parent: Instance, tint: Color3, opacity: number, border: boolean?): Frame
	local frame = Screen.frame(parent, {
		AnchorPoint = center,
		BackgroundColor3 = tint,
		BackgroundTransparency = 1 - opacity,
	})
	if border then
		Ui.stroke(ink, 1).Parent = frame
	end
	return frame
end

local function place(frame: GuiObject, x: number, y: number, w: number, h: number, degrees: number?)
	frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
	frame.Size = UDim2.fromOffset(math.max(1, math.round(w)), math.max(1, math.round(h)))
	frame.Rotation = degrees or 0
end

local function moving(canvas: Canvas, frame: Frame): Frame
	table.insert(canvas.moving, frame)
	return frame
end

local function span(w: number, h: number): number
	return math.sqrt(w * w + h * h) + 20
end

local function ray(parent: Instance, tint: Color3, opacity: number): Frame
	local frame = rect(parent, tint, opacity)
	local gradient = Kit.gradient(frame, tint, tint, 90)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.36, 0.32),
		NumberSequenceKeypoint.new(0.53, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	return frame
end

local function trail(parent: Instance, tint: Color3, opacity: number, reverse: boolean?): Frame
	local frame = rect(parent, tint, opacity)
	local grad = Kit.gradient(frame, tint, tint, 0)
	grad.Transparency = if reverse then NumberSequence.new(1, 0) else NumberSequence.new(0, 1)
	return frame
end

local function star(parent: Instance, tint: Color3, size: number, cross: boolean): (Frame, { Frame })
	local root = rect(parent, tint, 1)
	local bars = { root }
	root.Size = UDim2.fromOffset(size, math.max(1, math.floor(size / 3)))
	if cross then
		local vertical = rect(root, tint, 1)
		vertical.Position = UDim2.fromScale(0.5, 0.5)
		vertical.Size = UDim2.fromOffset(math.max(1, math.floor(size / 3)), size)
		table.insert(bars, vertical)
	end
	return root, bars
end

local function starfield(
	parent: Instance,
	count: number,
	crosses: number,
	seed: number,
	opacity: number?
): FieldPose
	local random = Random.new(seed)
	local palette = { white, ice, gold }
	local stars = {}
	for i = 1, count do
		local size = if i <= crosses then random:NextInteger(4, 9) else random:NextInteger(1, 3)
		local frame, bars = star(parent, palette[i % #palette + 1], size, i <= crosses)
		frame.Name = "SkyStar"
		frame.Position = UDim2.fromScale(random:NextNumber(), random:NextNumber())
		table.insert(stars, {
			bars = bars,
			phase = random:NextNumber(0, tau),
			speed = random:NextNumber(1, 3),
		})
	end
	return function(_w, _h, t)
		for _, point in stars do
			local fade = 0.32 + 0.26 * math.sin(point.phase + point.speed * t)
			for _, bar in point.bars do
				bar.BackgroundTransparency = 1 - (1 - fade) * (opacity or 1)
			end
		end
	end
end

local function constellation(parent: Instance, points: { Vector2 }, tint: Color3, accent: Color3?): FieldPose
	local edges: { Frame } = {}
	local nodes: { Frame } = {}
	for i = 1, #points do
		nodes[i] = rect(parent, white, 0.92)
		nodes[i].Name = "ConstellationStar"
		if i > 1 then
			edges[i - 1] = rect(parent, if accent and i % 3 == 0 then accent else tint, 0.72)
			edges[i - 1].Name = "ConstellationEdge"
		end
	end
	return function(w, h, t)
		local x = math.sin(t * 0.42) * w * 0.025
		local y = math.sin(t * 0.54) * h * 0.023
		for i, point in points do
			local a = Vector2.new(point.X * w + x, point.Y * h + y)
			local size = if i % 3 == 1 then 5 else 3
			place(nodes[i], a.X, a.Y, size, size, 45)
			nodes[i].BackgroundTransparency = 0.23 + 0.19 * math.sin(t * 3 + i)
			if i > 1 then
				local previous = points[i - 1]
				Kit.aim(edges[i - 1], previous.X * w + x, previous.Y * h + y, a.X, a.Y, 2)
				edges[i - 1].BackgroundTransparency = 0.28 + 0.14 * math.sin(t * 1.4 + i)
			end
		end
	end
end

local function disc(parent: Instance, tint: Color3, opacity: number): Frame
	local frame = rect(parent, tint, opacity)
	Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
	return frame
end

-- Build a sprite once from flat pixel runs, merging identical runs across adjacent rows.
local function pixelSprite(parent: Instance, grid: { string }, palette: { [string]: Color3 }): Frame
	local sprite = rect(parent, ink, 0)
	local width, height = #grid[1], #grid
	local previous: { [string]: { frame: Frame, first: number } } = {}
	for y, row in grid do
		local current: typeof(previous) = {}
		local left = 1
		while left <= #row do
			local key = row:sub(left, left)
			local right = left + 1
			while row:sub(right, right) == key do
				right += 1
			end
			local tint = palette[key]
			if tint then
				local length = right - left
				local id = `{left}/{key}/{length}`
				local run = previous[id] or { frame = rect(sprite, tint, 1), first = y }
				local last = y - run.first + 1
				run.frame.Position =
					UDim2.fromScale((left - 1 + length / 2) / width, (run.first - 1 + last / 2) / height)
				run.frame.Size = UDim2.fromScale(length / width, last / height)
				current[id] = run
			end
			left = right
		end
		previous = current
	end
	return sprite
end

local function phoenix(canvas: Canvas): Pose
	local tint = rect(canvas.root, white, 0.42)
	tint.Name = "EmberTint"
	tint.Position = UDim2.fromScale(0.5, 0.5)
	tint.Size = UDim2.fromScale(1, 1)
	Kit.gradient(tint, color("#451A03"), color("#7C2D12"), 28)
	local rays: { Frame } = {}
	for i = 1, 6 do
		rays[i] = ray(canvas.root, if i % 2 == 0 then cream else color("#FB923C"), 0.21)
		rays[i].Name = "EmberRay"
	end
	local embers = {}
	local random = Random.new(518)
	for i = 1, 24 do
		embers[i] = {
			frame = moving(canvas, Kit.ember(canvas.root)),
			x = ((i - 1) % 6 + random:NextNumber()) / 6,
			y = (math.floor((i - 1) / 6) + random:NextNumber()) / 4,
			offset = random:NextNumber(),
			seed = random:NextNumber(0, tau),
			lifetime = random:NextNumber(0.88, 1.9),
			speed = random:NextNumber(55, 130),
			size = random:NextNumber(4, 9),
			tongue = i % 3 ~= 0,
		}
	end
	return function(w, h, t, _cycles, still)
		tint.BackgroundTransparency = 0.58 + math.sin(t * 1.8) * 0.13
		local length = span(w, h)
		for i, beam in rays do
			local offset = (i - 3.5) / 5.5 * length + math.sin(t * 0.65 + i) * 12
			place(beam, w * 0.5 + offset * 0.57, h * 0.5 + offset * 0.82, length, length * 0.11, -35)
		end
		if still then
			return
		end
		local padX, padY = math.min(26, w / 2), math.min(10, h / 2)
		for _, ember in embers do
			local life = (t / ember.lifetime + ember.offset) % 1
			local travel = math.min(ember.speed * ember.lifetime, h - 2 * padY)
			Kit.poseEmber(
				ember.frame,
				Vector2.new(
					padX + (w - 2 * padX) * ember.x,
					padY + travel + (h - 2 * padY - travel) * ember.y
				),
				life,
				life * ember.lifetime,
				ember.seed,
				travel / ember.lifetime,
				ember.size,
				ember.tongue
			)
		end
	end
end

local function skyWhale(canvas: Canvas): Pose
	local banks = {}
	for i = 1, 3 do
		local cloud = rect(canvas.root, ice, 0)
		for j = 1, 7 do
			local top = (j * 13 + i * 7) % 35
			local pixel = rect(cloud, if j % 2 == 0 then color("#E0F2FE") else ice, 0.31 + i * 0.075)
			pixel.Position = UDim2.fromScale((j - 0.5) / 7, 0.56 - top / 180)
			pixel.Size = UDim2.fromScale(0.149, 0.19 + top / 105)
		end
		banks[i] = cloud
	end
	return function(w, h, t)
		for i, bank in banks do
			local width = w * (0.74 + i * 0.17)
			local x = ((0.14 + i * 0.23) * (w + width) + t * (25 + i * 20)) % (w + width) - width / 2
			place(bank, x, h * (0.08 + i * 0.23), width, math.min(152, h * (0.23 + i * 0.04)))
		end
	end
end

local function skyDragon(canvas: Canvas): Pose
	local ribbons = {}
	for i = 1, 4 do
		local tint = if i % 2 == 0 then color("#FDE047") else color("#34D399")
		ribbons[i] = Kit.taperedRibbon(canvas.root, 15, { tint }, "DragonRibbon")
	end
	return function(w, h, t)
		for i, draw in ribbons do
			local life = (t * 0.42 * 0.45 + (i - 0.5) / #ribbons) % 1
			Kit.risingRibbon(draw, Vector2.new(w * 0.5, h * 0.58), w * 1.16, h * 0.78, 3 + i, life)
		end
	end
end

local function cometGecko(canvas: Canvas): Pose
	local glow = ray(canvas.root, color("#06B6D4"), 0.26)
	local meteors: { Frame } = {}
	for i = 1, 14 do
		meteors[i] = moving(canvas, trail(canvas.root, if i % 3 == 1 then gold else color("#22D3EE"), 0.85))
	end
	return function(w, h, t)
		local width, height = w + 260, h + 224
		place(glow, w * 0.55, h * 0.49, span(w, h), h * 0.40, -42)
		for i, meteor in meteors do
			local distance = t * (160 + i % 5 * 21)
			local x = (i * 0.618 * width - distance) % width - 130
			local y = (i * 0.377 * height + distance * math.tan(math.rad(42))) % height - 112
			place(meteor, x, y, 50 + i % 5 * 21, 2 + i % 3, -42)
		end
	end
end

local function moonFisher(canvas: Canvas): Pose
	local stars = starfield(canvas.root, 25, 18, 823)
	local maps = {
		constellation(canvas.root, {
			Vector2.new(0.10, 0.76),
			Vector2.new(0.19, 0.64),
			Vector2.new(0.27, 0.54),
			Vector2.new(0.23, 0.48),
			Vector2.new(0.16, 0.52),
		}, cyan, cream),
		constellation(canvas.root, {
			Vector2.new(0.50, 0.16),
			Vector2.new(0.60, 0.20),
			Vector2.new(0.71, 0.21),
			Vector2.new(0.77, 0.27),
		}, ice, gold),
		constellation(canvas.root, {
			Vector2.new(0.63, 0.63),
			Vector2.new(0.72, 0.69),
			Vector2.new(0.77, 0.79),
			Vector2.new(0.86, 0.83),
			Vector2.new(0.93, 0.78),
			Vector2.new(0.91, 0.71),
		}, ice, cream),
	}
	return function(w, h, t)
		stars(w, h, t)
		for _, map in maps do
			map(w, h, t)
		end
	end
end

local function voidCore(canvas: Canvas): Pose
	local stars = starfield(canvas.root, 5, 0, 712, 0.34)
	local rings: { { Frame } } = {}
	local slate = color("#94A3B8")
	for i = 1, 4 do
		local length = 18 + i * 4
		local dotWidth = 2.5 / length
		local keys = { NumberSequenceKeypoint.new(0, 1) }
		for j = 1, 4 do
			local left = (j - 0.5) / 4 - dotWidth / 2
			local right = left + dotWidth
			table.insert(keys, NumberSequenceKeypoint.new(left - 0.001, 1))
			table.insert(keys, NumberSequenceKeypoint.new(left, 0))
			table.insert(keys, NumberSequenceKeypoint.new(right, 0))
			table.insert(keys, NumberSequenceKeypoint.new(right + 0.001, 1))
		end
		table.insert(keys, NumberSequenceKeypoint.new(1, 1))
		local gaps = NumberSequence.new(keys)
		local dots: { Frame } = {}
		for j = 1, 6 do
			local tint = if i == 4 and j % 3 == 0
				then color("#FDE047")
				elseif (i + j) % 3 == 0 then ice
				else slate
			local strip = rect(canvas.root, white, 0.8)
			strip.Name = `LensingRing{i}`
			Kit.gradient(strip, tint, tint, 0).Transparency = gaps
			dots[j] = strip
		end
		rings[i] = dots
	end
	local gravity: { { Frame } } = {}
	for i = 1, 4 do
		gravity[i] = {}
		for j = 1, 8 do
			local tint = if i == 4 then cream elseif i % 2 == 0 then slate else ice
			local line = rect(canvas.root, tint, 0.72 - j * 0.045)
			line.Name = "GravityArc"
			gravity[i][j] = line
		end
	end

	local amber, yellow, orange = color("#F8B33F"), color("#FFE6A0"), color("#D97023")
	local bands = {
		{ width = 0.93, height = 0.91, tint = amber },
		{ width = 0.86, height = 0.79, tint = color("#FFD25A") },
		{ width = 0.79, height = 0.65, tint = yellow },
	}
	local accretion: { Frame } = {}
	for i = 1, 15 do
		local row = (i - 8) / 7.5
		local outer = math.sqrt(1 - row * row)
		local keys = { ColorSequenceKeypoint.new(0, orange) }
		local edges = {}
		local tint = orange
		for _, band in bands do
			if math.abs(row) < band.height then
				local width = band.width * math.sqrt(1 - (row / band.height) ^ 2)
				local edge = (1 - width / outer) / 2
				table.insert(keys, ColorSequenceKeypoint.new(edge - 0.001, tint))
				table.insert(keys, ColorSequenceKeypoint.new(edge, band.tint))
				table.insert(edges, { at = 1 - edge, outer = tint, inner = band.tint })
				tint = band.tint
			end
		end
		for j = #edges, 1, -1 do
			local edge = edges[j]
			table.insert(keys, ColorSequenceKeypoint.new(edge.at, edge.inner))
			table.insert(keys, ColorSequenceKeypoint.new(edge.at + 0.001, edge.outer))
		end
		table.insert(keys, ColorSequenceKeypoint.new(1, orange))
		local strip = rect(canvas.root, white, 1)
		strip.Name = "AccretionBand"
		Kit.gradient(strip, white, white, 0).Color = ColorSequence.new(keys)
		accretion[i] = strip
	end
	local rim = disc(canvas.root, color("#FFF4C6"), 1)
	local horizon = disc(canvas.root, color("#030308"), 1)
	horizon.Name = "EventHorizon"

	local plasma: { { Frame } } = {}
	for i, glow in { 0.32, 0.9, 1 } do
		plasma[i] = {}
		for j = 1, 2 do
			local beam = rect(canvas.root, white, glow)
			beam.Name = if j == 1 then "PlasmaLeft" else "PlasmaRight"
			local gradient = Kit.gradient(beam, orange, orange, if j == 1 then 180 else 0)
			local core = if i == 3 then color("#FFF7C7") elseif i == 2 then cream else amber
			gradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, core),
				ColorSequenceKeypoint.new(0.15, core),
				ColorSequenceKeypoint.new(0.45, amber),
				ColorSequenceKeypoint.new(1, orange),
			})
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.55, 0),
				NumberSequenceKeypoint.new(1, 0.36),
			})
			plasma[i][j] = beam
		end
	end
	local flares: { Frame } = {}
	for i = 1, 4 do
		flares[i] = rect(canvas.root, if i % 3 == 0 then cream else amber, 0.7)
	end

	return function(w, h, t, _cycles, _still, x, y, _impact, ovalBottom)
		stars(w, h, t)
		local oldHeight = math.clamp(math.min(w, h) * 0.43, 116, 278)
		-- One extra pixel accommodates rounding the band geometry.
		local clearance = math.min(y, h - y, if ovalBottom then ovalBottom - y - 17 else math.huge)
		local height = math.max(0, math.min(oldHeight * 1.3, 2 * clearance, w * 0.95))
		local showOval = height >= 4
		local width = height / 1.6
		for i, lines in gravity do
			local side = if i <= 2 then -1 else 1
			local hemisphere = if i % 2 == 0 then -1 else 1
			local reach = if side < 0 then x else w - x
			local bend = math.min(h * 0.37, math.max(height, oldHeight * 0.58)) * (1 + 0.06 * math.sin(t + i))
			local a = Vector2.new(x + side * width * 0.26, y + hemisphere * height * 0.17)
			local b = Vector2.new(x + side * width * 0.18, y + hemisphere * bend * 0.94)
			local c = Vector2.new(x + side * (width * 0.7 + reach * 0.30), y + hemisphere * bend * 1.18)
			local d = Vector2.new(x + side * reach * 0.86, y + hemisphere * bend * 0.66)
			local previous = a
			for j, line in lines do
				local u = j / #lines
				local ab, bc, cd = a:Lerp(b, u), b:Lerp(c, u), c:Lerp(d, u)
				local point = ab:Lerp(bc, u):Lerp(bc:Lerp(cd, u), u)
				Kit.aim(line, previous.X, previous.Y, point.X, point.Y, if j <= 3 then 2 else 1.5)
				previous = point
			end
		end
		for i, dots in rings do
			local spread = 1 + 0.08 * math.sin(t * 0.65 - i * 0.8)
			local rx = (width * 0.57 + w * 0.032 * i ^ 1.84) * spread
			local ry = (height * 0.56 + h * 0.037 * i ^ 1.59) * spread
			for j, dot in dots do
				local a = j * tau / #dots + t * (if i % 2 == 0 then -0.065 else 0.075) + i * 0.36
				place(
					dot,
					x + math.cos(a) * rx,
					y + math.sin(a) * ry,
					18 + i * 4,
					if j % 3 == 0 then 3 else 2,
					math.deg(math.atan2(math.cos(a) * ry, -math.sin(a) * rx))
				)
				dot.BackgroundTransparency = 0.15 + 0.10 * math.sin(t * 0.74 + i + j)
			end
		end
		for i, strip in accretion do
			strip.Visible = showOval
			local row = (i - 8) / 7.5
			place(strip, x, y + row * height / 2, width * math.sqrt(1 - row * row), height / 15 + 1)
		end
		local eventDiameter = width * 0.89
		rim.Visible, horizon.Visible = showOval, showOval
		place(rim, x, y, eventDiameter + 5, eventDiameter + 5)
		place(horizon, x, y, eventDiameter, eventDiameter)
		local beamWidths = { x + 4, w - x + 4 }
		local beamHeights = { 0.12, 0.061, 0.028 }
		for i, beams in plasma do
			for j, beam in beams do
				local length = beamWidths[j]
				place(beam, x + (j * 2 - 3) * (length / 2 - 1), y, length, height * beamHeights[i])
			end
		end
		for i, flare in flares do
			local flow = (i / #flares + t * 0.22) % 1
			place(
				flare,
				flow * w,
				y + (i % 3 - 1) * height * 0.027,
				(12 + 22 * (1 - math.abs(flow * 2 - 1))) * (1 + i % 3),
				2 + i % 3 * 2
			)
		end
	end
end

local bonePalette = { k = ink, b = color("#EDE6D6"), s = color("#94A3B8") }
local boneShapes = {
	{ "k....k", "kbkkbk", "kbbbbk", "kbkkbk", ".kssk.", "..kk.." }, -- horns and jaw
	{ "kk...kk", "kbbbbbk", ".kbbbk.", "..ksk..", ".kbbbk.", "kk...kk" }, -- femur
	{ "..kkk..", ".kbkbk.", "kbbkbbk", "ks.k.sk", ".ksksk.", "..kkk.." }, -- ribs
	{ "...k...", "..kbk..", "kkbbbkk", "kbbbsbk", ".ksssk.", "..kkk.." }, -- vertebra
}

local function boneDragon(canvas: Canvas): Pose
	local mist = { ray(canvas.root, color("#155E63"), 0.38), ray(canvas.root, color("#0F766E"), 0.22) }
	local bones: { Frame } = {}
	for i, shape in boneShapes do
		bones[i] = pixelSprite(canvas.root, shape, bonePalette)
	end

	local teal, pale = color("#5EEAD4"), color("#CCFBF1")
	local flames = {}
	for i = 1, 6 do
		local body = disc(canvas.root, teal, 0.86)
		local gradient = Kit.gradient(body, teal, pale, 90)
		gradient.Transparency = NumberSequence.new(0.36, 0)
		local tails = { rect(canvas.root, teal, 0.55), rect(canvas.root, teal, 0.30) }
		flames[i] = { body = body, tails = tails }
	end
	return function(w, h, t)
		for i, fog in mist do
			place(
				fog,
				w * 0.5 + math.sin(t * 0.6 + i) * w * 0.09,
				h * (0.35 + i * 0.22),
				w * 1.28,
				h * 0.41,
				if i == 1 then 8 else -9
			)
		end
		for i, bone in bones do
			local age = (i * 0.236 + t * (0.10 + i * 0.012)) % 1
			local size = math.clamp(w * 0.085, 25, 57) * (0.68 + i * 0.08)
			place(
				bone,
				w * ((i * 0.38197) % 1) + math.sin(age * tau + i) * 22,
				h * (1.12 - age * 1.26),
				size,
				size * (#boneShapes[i] / #boneShapes[i][1]),
				-24 + age * 65
			)
		end
		for i, flame in flames do
			local age = (i * 0.376 + t * (0.15 + i % 3 * 0.045)) % 1
			local x = w * ((i * 0.618) % 1)
			local y = h * (1.06 - age * 1.14)
			local sway = age * 12 + i
			local size = 8 + i % 3 * 4
			local px = x + math.sin(sway) * 16
			place(flame.body, px, y, size, size * 1.35, math.cos(sway) * -16)
			flame.body.BackgroundTransparency = 1 - math.sin(age * math.pi) * 0.89
			local lastX, lastY = px, y + size * 0.23
			for j, tail in flame.tails do
				local nx = x + math.sin(sway - j * 0.54) * 16
				local ny = y + size * (0.23 + j * 0.51)
				Kit.aim(tail, lastX, lastY, nx, ny, size * (0.61 - j * 0.18))
				tail.BackgroundTransparency = 1 - math.sin(age * math.pi) * (0.73 - j * 0.17)
				lastX, lastY = nx, ny
			end
		end
	end
end

local function starAngler(canvas: Canvas): Pose
	local field = moving(canvas, rect(canvas.root, ink, 0))
	field.Name = "AbyssStars"
	field.Position = UDim2.fromScale(0.5, 0.5)
	field.Size = UDim2.fromScale(1, 1)
	local stars = starfield(field, 30, 11, 681, 0.74)
	return function(w, h, t)
		stars(w, h, t)
	end
end

local function redBalloon(canvas: Canvas): Pose
	local clouds: { Frame } = {}
	for i = 1, 3 do
		clouds[i] = ray(canvas.root, color("#500724"), 0.8)
	end
	local balloons: { Frame } = {}
	for i = 1, 21 do
		local balloon = rect(canvas.root, color("#BE123C"), 0.94, true)
		Kit.gradient(balloon, color("#FB7185"):Lerp(color("#BE123C"), 1 - i / 26), color("#881337"), 36)
		Ui.corner(7).Parent = balloon
		local glint = rect(balloon, white, 0.95)
		glint.Position, glint.Size = UDim2.fromScale(0.27, 0.26), UDim2.fromScale(0.17, 0.18)
		local knot = rect(balloon, color("#9F1239"), 1)
		knot.Position, knot.Size, knot.Rotation = UDim2.fromScale(0.5, 1), UDim2.fromOffset(4, 4), 45
		local thread = rect(balloon, color("#FDA4AF"), 0.78)
		thread.Position, thread.Size, thread.Rotation =
			UDim2.fromScale(0.52, 1.34), UDim2.fromScale(0, 0.6) + UDim2.fromOffset(1, 0), -6
		balloons[i] = balloon
	end
	return function(w, h, t)
		for i, cloud in clouds do
			local width = w * (0.82 + i * 0.13)
			local x = ((i * 0.37) * (w + width) + t * (10 + i * 5)) % (w + width) - width / 2
			place(cloud, x, h * i * 0.26, width, h * 0.31, -3)
		end
		for i, balloon in balloons do
			local depth = (i - 1) / 20
			local size = 9 + depth * (math.clamp(w * 0.075, 20, 52) - 9)
			local speed = 27 + 48 * depth
			local swaySpeed = 0.7 + depth * 0.3
			local sway = t * swaySpeed + i
			local y = (i * 0.38197 * (h + 160) - t * speed) % (h + 160) - 60
			local x = (i * 0.61803 % 1) * w + math.sin(sway) * speed * math.tan(math.rad(5)) / swaySpeed
			place(balloon, x, y, size, size * 1.22, math.sin(sway) * 5)
		end
	end
end

local function aurora(parent: Instance, palette: { Color3 }, opacity: number, angle: number): FieldPose
	local ribbons: { Frame } = {}
	for i = 1, #palette do
		ribbons[i] = ray(parent, palette[i], opacity)
	end
	return function(w, h, t)
		local length = span(w, h)
		for i, ribbon in ribbons do
			local wave = math.sin(t * 0.82 + i * 1.4)
			place(
				ribbon,
				w * 0.5 + (i - (#palette + 1) / 2) * w * 0.16,
				h * (0.28 + i * 0.12) + wave * 22,
				length,
				length * (0.10 + i * 0.028),
				angle + wave * 8
			)
		end
	end
end

local function prime(canvas: Canvas): Pose
	local random = Random.new(714)
	local frost = color("#D9DEFF")
	local stars = {}
	for i = 1, 15 do
		local cross = i % 6 == 0
		local size = if cross then 5 else random:NextInteger(1, 3)
		local frame, bars = star(canvas.root, if i % 3 == 0 then frost else white, size, cross)
		frame.Name = "PrimeStar"
		frame.Position = UDim2.fromScale(
			((i - 1) % 5 + random:NextNumber(0.2, 0.8)) / 5,
			0.05 + (math.floor((i - 1) / 5) + random:NextNumber(0.2, 0.8)) * 0.18
		)
		stars[i] = { bars = bars, phase = random:NextNumber(0, tau), speed = random:NextNumber(1.6, 3.2) }
	end

	-- Prime's sky is a starlit night only: no cloud banks or curling waves, so nothing is left standing
	-- once the ascent ends.
	return function(_w, _h, t, _cycles, still)
		for _, point in stars do
			local fade = if still then 0.22 else 0.30 + 0.23 * math.sin(point.phase + point.speed * t)
			for _, bar in point.bars do
				bar.BackgroundTransparency = fade
			end
		end
	end
end

local function astral(canvas: Canvas): Pose
	local random = Random.new(496)
	local stars = {}
	-- Jitter one point within each tile to leave open black sky between constellations.
	for i = 1, 30 do
		local cross = i % 8 == 0
		local size = if cross then 3 else random:NextInteger(1, 3)
		local frame, bars = star(canvas.root, if i % 4 == 0 then ice else white, size, cross)
		if not cross then
			frame.Size = UDim2.fromOffset(size, size)
		end
		frame.Name = "SkyStar"
		frame.Position = UDim2.fromScale(
			((i - 1) % 6 + random:NextNumber(0.12, 0.88)) / 6,
			(math.floor((i - 1) / 6) + random:NextNumber(0.12, 0.88)) / 5
		)
		stars[i] = { bars = bars, phase = random:NextNumber(0, tau), speed = random:NextNumber(0.8, 2) }
	end
	return function(_w, _h, t)
		for _, point in stars do
			local fade = 0.28 + 0.22 * math.sin(point.phase + t * point.speed)
			for _, bar in point.bars do
				bar.BackgroundTransparency = fade
			end
		end
	end
end

-- Tung-Tung's Italian brainrots, one per swing: a sneaker shark, a crocodile bomber plane and a ballerina
-- cappuccino. k ink, b body, l light, s shade, w accent (sneakers, wings, tutu).
local props = {
	{
		name = "SneakerShark",
		grid = {
			"....bb....",
			"...bbb...b",
			".bbbbbbbbb",
			"kbllllbbb.",
			"..ww..ww..",
			"..ww..ww..",
		},
		body = color("#51B6DA"),
		light = color("#EAF6FB"),
		shade = color("#32577C"),
		shoes = color("#3B82F6"),
	},
	{
		name = "BomberCroc",
		grid = {
			".....ww.....",
			"bb..wwww..b.",
			"kbbbbbbbbbb.",
			"lbbbbbbbbbbb",
			"....wwww....",
			".....ww.....",
		},
		body = color("#6E9E45"),
		light = color("#FACC15"),
		shade = color("#4B5563"),
		shoes = color("#9CA3AF"),
	},
	{
		name = "BallerinaCappuccino",
		grid = {
			"..llll..",
			".bbbbbbk",
			".bkbbkbk",
			".bbbbbb.",
			"..bbbb..",
			".wwwwww.",
			"...ss...",
			"..s..s..",
		},
		body = color("#E7C9A9"),
		light = color("#8B5A2B"),
		shade = color("#F472B6"),
		shoes = color("#FBCFE8"),
	},
}

local comicRed = color("#E11D2E")
local comicYellow = color("#FFD633")
local comicInk = color("#0B101B")
local comicWhite = color("#FFFFFF")

-- Pixel impact starburst (after the comic reference): an irregular 12-point crimson star around a yellow
-- inner star and a jagged white core, a stepped black outline, a yellow dithered glow, a small crimson
-- star at bottom-left and a tiny yellow star at top-right. r red, y yellow, w white, k ink, d dither.
local BURST = {
	"..........d.k.d.....d.dkd",
	".........d.krk.d.....dkyk",
	"......d.d.dkrkd.d.d.d.dkd",
	".d.d.d.d.d.krk.d.d.d.d.d.",
	"d.d.d.d.k.dkrkd.k.d.d.d.d",
	".dkd.d.krkkrrrkkrk.d.dkd.",
	"dkrkkkdkrrkrrrkrrkdkkkrkd",
	".dkkrrkkkrryryrrrkkrrrkd.",
	"d.d.krrryyryryrrrrrrkkd.d",
	".d.d.krrryyyyyyyrrrk.d.d.",
	"..d.kkkyyyywwyyyyyykd.d..",
	".d.krrrryyywwwwyyrrrkd...",
	"..dkrrrryyywwwwyyrrrk.d..",
	".d.dkkyyyyywwyyyyrkk.d...",
	"..d.dkrrryyyyyyyrrrkd.d..",
	".d.dkrrrrrryryryyrrrkd.d.",
	"..dkrrkkkrryryrrrkkrrkd..",
	".d.dkk.krrkrrrkrrk.kkd.d.",
	"d.d.d.dkrkkrrrkkrkd.d.d..",
	".d.d.d.dkd.krk.dkd.d.d...",
	"d.k.d.d.d.dkrkd.d.d......",
	".krk.d.d.d.krk.d.d.......",
	"krrrk.d...dkrkd..........",
	".krk.d...d.dkd.d.........",
	"k.k.k.d...d.d.d..........",
}
-- Callout backing: a wide spiky crimson-and-yellow comic burst with a black pixel outline.
local BADGE = {
	"................k................",
	"..........kkk..krk..kkk..........",
	".....kk..krrrkkrrrkkrrrk..kkk....",
	"....krrkkkrrrryyryyyrrrkkkrrrk...",
	".....krrrryyyyyyyyyyyyyrrrrkk....",
	"....kkkryyyyyyyyyyyyyyyyyyykk....",
	"...krrrryyyyyyyyyyyyyyyyyrrrrk...",
	"...kkyyyyyyyyyyyyyyyyyyyyyrkkk...",
	"..krrrrryyyyyyyyyyyyyyyyyrrrrrk..",
	"...kkkrryyyyyyyyyyyyyyyyyykkkk...",
	".....krrrryyyyyyyyyyyyyrrrrk.....",
	"......kkkkrrrryrryyyrrrkkkkrk....",
	".........krrrkkrrrkkrrrk...k.....",
	"..........kkk..krk..kkrk.........",
	"................k.....k..........",
}
local PIXEL_PALETTE = { r = comicRed, w = comicWhite, k = comicInk, y = comicYellow, d = comicYellow }
-- Per-glyph opacity: the dither reads as a soft yellow glow rather than a solid checkerboard.
local PIXEL_ALPHA: { [string]: number } = { d = 0.45 }

-- Weighted callouts. pickCallout never returns the same phrase three hits in a row.
local CALLOUTS = {
	{ text = "POW!", weight = 3 },
	{ text = "AURA", weight = 3 },
	{ text = "+AURA", weight = 3 },
	{ text = "+INFINITE AURA", weight = 2 },
	{ text = "AURA FARMER", weight = 2 },
}
local function pickCallout(rng: Random, banned: string?): string
	local total = 0
	for _, c in CALLOUTS do
		if c.text ~= banned then
			total += c.weight
		end
	end
	local roll = rng:NextNumber() * total
	for _, c in CALLOUTS do
		if c.text ~= banned then
			roll -= c.weight
			if roll <= 0 then
				return c.text
			end
		end
	end
	return CALLOUTS[1].text
end

-- A pixel grid packed into scanline strips (one frame per run of up to ten colour changes, coloured by
-- a stepped UIGradient), laid out in scale units so the sprite stays crisp at any size.
local function packedSprite(parent: Instance, grid: { string }, palette: { [string]: Color3 })
	local width, height = #grid[1], #grid
	for row, pattern in grid do
		local first = pattern:find("[^.]")
		if not first then
			continue
		end
		local last = #pattern
		while pattern:sub(last, last) == "." do
			last -= 1
		end
		local start = first
		while start <= last do
			local stop, changes = start + 1, 0
			while stop <= last do
				if pattern:sub(stop, stop) ~= pattern:sub(stop - 1, stop - 1) then
					changes += 1
					if changes == 10 then
						break
					end
				end
				stop += 1
			end
			local span = stop - start
			local strip = Instance.new("Frame")
			strip.Name = "PixelRow"
			strip.BorderSizePixel = 0
			strip.BackgroundColor3 = Color3.new(1, 1, 1)
			strip.Position = UDim2.fromScale((start - 1) / width, (row - 1) / height)
			strip.Size = UDim2.new(span / width, 0, 1 / height, 1)
			local colors, opacity = {}, {}
			local function key(at: number, glyph: string)
				table.insert(colors, ColorSequenceKeypoint.new(at, palette[glyph] or comicInk))
				table.insert(opacity, NumberSequenceKeypoint.new(at, if glyph == "." then 1 else PIXEL_ALPHA[glyph] or 0))
			end
			key(0, pattern:sub(start, start))
			for i = start + 1, stop - 1 do
				local before, after = pattern:sub(i - 1, i - 1), pattern:sub(i, i)
				if before ~= after then
					local at = (i - start) / span
					key(at - 0.001, before)
					key(at, after)
				end
			end
			key(1, pattern:sub(stop - 1, stop - 1))
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(colors)
			gradient.Transparency = NumberSequence.new(opacity)
			gradient.Parent = strip
			strip.Parent = parent
			start = stop
		end
	end
end

local function canvasGroup(parent: Instance, name: string): CanvasGroup
	local group = Instance.new("CanvasGroup")
	group.Name = name
	group.AnchorPoint = center
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.Visible = false
	group.Parent = parent
	return group
end

local function tungTungSahur(canvas: Canvas): Pose
	local dawn = aurora(canvas.root, { color("#FB923C"), color("#DC183D"), color("#FDBA74") }, 0.53, -12)
	local sprites: { Frame } = {}
	local aspects: { number } = {}
	for i, prop in props do
		local sprite = pixelSprite(canvas.root, prop.grid, {
			k = ink,
			b = prop.body,
			l = prop.light,
			s = prop.shade,
			w = prop.shoes,
		})
		sprite.Name = prop.name
		sprites[i] = sprite
		aspects[i] = #prop.grid / #prop.grid[1]
	end

	-- The pixel starburst and its eight red and yellow, black-edged spikes shooting outward.
	local burst = canvasGroup(canvas.root, "ComicBurst")
	packedSprite(burst, BURST, PIXEL_PALETTE)
	local wedges: { Frame } = {}
	for i = 1, 8 do
		local wedge = rect(canvas.root, if i % 2 == 0 then comicYellow else comicRed, 1, true)
		wedge.Name = "BurstWedge"
		wedge.Visible = false
		wedges[i] = wedge
	end

	-- Exactly one callout badge: the jagged pixel frame behind blocky pixel lettering and a drop shadow.
	local badge = canvasGroup(canvas.root, "AuraBadge")
	packedSprite(badge, BADGE, PIXEL_PALETTE)
	-- Chunky, tilted comic lettering: a sunlit yellow-to-orange fill, a 2 px black outline and a black
	-- drop shadow.
	local function lettering(name: string, offset: number): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.AnchorPoint = center
		label.Position = UDim2.new(0.5, offset, 0.5, offset)
		label.Size = UDim2.fromScale(0.74, 0.46)
		label.TextScaled = true
		label.Font = Enum.Font.LuckiestGuy
		label.TextColor3 = if offset > 0 then comicInk else comicWhite
		local stroke = Instance.new("UIStroke")
		stroke.Color = comicInk
		stroke.Thickness = 2
		stroke.LineJoinMode = Enum.LineJoinMode.Miter
		stroke.Parent = label
		label.Parent = badge
		return label
	end
	local shadow = lettering("CalloutShadow", 3)
	local callout = lettering("Callout", 0)
	local sunlit = Instance.new("UIGradient")
	sunlit.Rotation = 90
	sunlit.Color = ColorSequence.new(color("#FFE600"), color("#FF9E00"))
	sunlit.Parent = callout

	local rng = Random.new(math.floor(os.clock() * 1000) % 2147483646 + 1)
	local lastPick, pickStreak = "", 0
	local currentHit = -1
	local turn, tilt = 0, 0

	local HIT = 0.75 -- beats the impact effects stay up (about 1.25 s at Kit.tungFrequency)
	local APPROACH = 1 -- beats each brainrot spends gliding in, so only one approaches at a time
	local BEAT = 1 / Kit.tungFrequency -- seconds per beat
	-- The contact point is locked on the strike frame, so the burst, badge and knockback stay where the
	-- bat met the brainrot while the bat itself sweeps on into its follow-through.
	local lockedHit, lockedX, lockedY = -1, 0, 0
	return function(w, h, t, cycles, still, x, y, impact)
		dawn(w, h, t)

		-- One brainrot per beat: it glides in over the beat before the strike, meets the bat at the strike,
		-- then spins out across the stage.
		local beat = if still then -0.45 else cycles - Kit.tungStrikePhase
		local hitAge = beat % 1
		local hit = not still and beat >= 0 and hitAge < HIT
		local hitIndex = math.floor(beat)
		local seconds = hitAge * BEAT
		local size = math.clamp(w * 0.095, 40, 78)
		local contactX = if impact then impact.X else x + size * 0.37
		local contactY = if impact then impact.Y else y + size * 0.14
		if beat >= 0 and (hitIndex ~= lockedHit or hitAge < 0.03) then
			lockedHit, lockedX, lockedY = hitIndex, contactX, contactY
		end
		local hitX, hitY = if beat >= 0 then lockedX else contactX, if beat >= 0 then lockedY else contactY
		local count = #sprites
		for i, sprite in sprites do
			local age = (beat - (i - 1) + APPROACH) % count - APPROACH
			local side = if i % 2 == 0 then 1 else -1
			local entry = if side > 0 then w + size else -size
			local exit = if side > 0 then -size * 2 else w + size * 2
			local tall = size * aspects[i]
			sprite.Visible = age < 0.73
			if age < 0 then
				local approach = 1 + age / APPROACH
				local glide = approach * approach * (3 - 2 * approach)
				place(
					sprite,
					entry + (contactX - entry) * glide,
					contactY - math.sin(glide * math.pi) * (26 + i * 9),
					size,
					tall,
					math.sin(approach * tau) * 8 * side
				)
			elseif sprite.Visible then
				local flight = math.clamp(age / 0.73, 0, 1)
				place(
					sprite,
					hitX + (exit - hitX) * (1 - (1 - flight) ^ 2),
					hitY - flight * h * 0.49 + flight ^ 2 * h * 0.22,
					size,
					tall,
					flight * -side * 520
				)
			end
		end

		-- A new hit rolls its one callout (never the same phrase three times running) and its angles.
		if hit and hitIndex ~= currentHit then
			currentHit = hitIndex
			local pick = pickCallout(rng, if pickStreak >= 2 then lastPick else nil)
			pickStreak = if pick == lastPick then pickStreak + 1 else 1
			lastPick = pick
			callout.Text = pick
			shadow.Text = pick
			turn = rng:NextInteger(-2, 2) * 6
			tilt = rng:NextNumber(-11, 11)
		end

		-- Starburst: pops 0.35x -> 1.15x -> 1.0x over 0.12 s, holds, then dissolves over 0.35 s.
		local live = hit and seconds < 0.65
		local scale = if seconds < 0.08
			then 0.35 + 0.8 * (seconds / 0.08)
			elseif seconds < 0.12 then 1.15 - 0.15 * ((seconds - 0.08) / 0.04)
			else 1
		local fade = math.clamp((seconds - 0.3) / 0.35, 0, 1)
		local radius = math.clamp(w * 0.07, 52, 96)
		burst.Visible = live
		if live then
			local side = radius * 2 * scale
			place(burst, hitX, hitY, side, side, turn)
			burst.GroupTransparency = fade
		end
		for i, wedge in wedges do
			local shoot = math.clamp(seconds / 0.3, 0, 1)
			wedge.Visible = live and shoot < 1
			if wedge.Visible then
				local angle = math.rad(turn + (i - 1) * 45 + 20)
				local reach = radius * (0.95 + 0.75 * (1 - (1 - shoot) ^ 2))
				local length = radius * (0.42 - 0.22 * shoot)
				place(
					wedge,
					hitX + math.cos(angle) * reach,
					hitY + math.sin(angle) * reach,
					length,
					math.max(3, radius * 0.07),
					math.deg(angle)
				)
				wedge.BackgroundTransparency = shoot ^ 2
			end
		end

		-- The single callout pops beside the burst on the side away from Tung-Tung, clear of the HUD.
		local shown = hit and seconds < 1.15
		badge.Visible = shown
		if shown then
			local width = math.clamp(150 + #callout.Text * 14, 210, 360)
			local height = width * 15 / 33
			local pop = if seconds < 0.08
				then 0.35 + 0.8 * (seconds / 0.08)
				elseif seconds < 0.12 then 1.15 - 0.15 * ((seconds - 0.08) / 0.04)
				else 1
			local away = if hitX >= x then 1 else -1
			local cx = math.clamp(hitX + away * (radius * 0.55 + width * 0.45), width / 2 + 8, w - width / 2 - 8)
			local cy = math.clamp(hitY - radius * 0.95 - seconds * 12, 96 + height / 2, math.max(96 + height / 2, h - 110 - height / 2))
			place(badge, cx, cy, width * pop, height * pop, tilt)
			badge.GroupTransparency = math.clamp((seconds - 0.8) / 0.35, 0, 1)
		end
	end
end

local recipes: { [string]: Recipe } = {
	Phoenix = { base = color("#451A03"), opacity = 0.48, build = phoenix },
	SkyWhale = { base = color("#0C4A6E"), tip = color("#1E3A8A"), opacity = 0.52, build = skyWhale },
	SkyDragon = { base = color("#064E3B"), opacity = 0.50, build = skyDragon },
	CometGecko = { base = color("#0F172A"), opacity = 0.58, build = cometGecko },
	MoonFisher = { base = color("#090D24"), opacity = 0.82, build = moonFisher },
	VoidCore = { base = color("#070C19"), opacity = 0.92, build = voidCore },
	BoneDragon = { base = color("#071314"), opacity = 0.86, build = boneDragon },
	StarAngler = {
		base = color("#030712"),
		tip = color("#0B1A3A"),
		opacity = 0.94,
		fadeRate = 5,
		build = starAngler,
	},
	RedBalloon = { base = color("#450A0A"), tip = color("#7F1D1D"), opacity = 0.74, build = redBalloon },
	NoillirkPrime = { base = color("#090D26"), opacity = 0.92, build = prime },
	AstralSovereign = { base = color("#05070D"), opacity = 1, build = astral },
	-- The flagship Robux mascot gets a richer GUI budget for its pixel starburst and callout art.
	TungTungSahur = {
		base = color("#280D2F"),
		tip = color("#9F1239"),
		opacity = 0.93,
		limit = 150,
		build = tungTungSahur,
	},
}

-- A scene's GUI budget: its own recipe limit, or the shared default.
function SkyTakeover.limitFor(mascotId: string): number
	local recipe = recipes[mascotId]
	return if recipe and recipe.limit then recipe.limit else SkyTakeover.activeLimit
end

-- The largest scene budget, for the client's whole-frame GUI budget.
function SkyTakeover.maxLimit(): number
	local most = SkyTakeover.activeLimit
	for _, recipe in recipes do
		most = math.max(most, recipe.limit or 0)
	end
	return most
end

function SkyTakeover.supports(mascotId: string): boolean
	return recipes[mascotId] ~= nil
end

local function buildScene(parent: GuiObject, mascotId: string, recipe: Recipe): Scene
	local root: CanvasGroup = Ui.make("CanvasGroup", {
		Name = mascotId,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = if recipe.tip then 1 else 1 - recipe.opacity,
		BackgroundColor3 = recipe.base,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		GroupTransparency = 1,
		Interactable = false,
		Visible = false,
		Parent = parent,
	})
	if recipe.tip then
		local backdrop = Screen.frame(root, {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1 - recipe.opacity,
		})
		Kit.gradient(backdrop, recipe.base, recipe.tip, 90)
	end
	local canvas: Canvas = { root = root, moving = {} }
	local pose = recipe.build(canvas)
	local count = 2 + Kit.guiCount(root) -- includes scene canvas and the takeover container
	assert(count <= (recipe.limit or SkyTakeover.activeLimit), mascotId .. " exceeds the takeover GUI budget " .. count)
	local dynamicCount = 0
	for _, frame in canvas.moving do
		dynamicCount += 1 + Kit.guiCount(frame)
	end
	return {
		canvas = canvas,
		pose = pose,
		count = count,
		size = Vector2.zero,
		dynamicCount = dynamicCount,
		fadeRate = recipe.fadeRate,
	}
end

export type Controller = {
	prepare: (string) -> (),
	play: (string, number, Vector2?, number?, number?, Vector2?, number?) -> (),
	stop: () -> (),
	reset: () -> (),
	update: (number) -> (),
	activeCount: () -> number,
	destroy: () -> (),
}

function SkyTakeover.create(parent: GuiObject, zIndex: number, stage: GuiObject?): Controller
	local root = Screen.frame(parent, {
		Name = "SkyTakeover",
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex,
		Interactable = false,
	})
	local scene: Scene? = nil
	local time, opacity, target = 0, 0, 0
	local cycles: number? = nil
	local elapsed: number? = nil
	local anchor: Vector2? = nil
	local contact: Vector2? = nil
	local ovalBottom: number? = nil
	local active = false

	local function clear()
		if active and scene then
			scene.canvas.root.Visible = false
			scene.still = nil
		end
		active = false
		time, opacity, target = 0, 0, 0
		cycles, elapsed, anchor, contact = nil, nil, nil, nil
		ovalBottom = nil
	end

	local function stop()
		if scene and scene.fadeRate and active and opacity > 0.005 and not Screen.reduceMotion then
			target = 0
		else
			clear()
		end
	end

	local function reset()
		clear()
		if scene then
			scene.canvas.root:Destroy()
			scene = nil
		end
	end

	local function prepare(mascotId: string)
		local recipe = recipes[mascotId]
		if not recipe or (scene and scene.canvas.root.Name == mascotId) then
			return
		end
		reset()
		scene = buildScene(root, mascotId, recipe)
	end

	return {
		prepare = prepare,
		play = function(mascotId, alpha, pivot, beat, age, impact, bottom)
			if not recipes[mascotId] or not pivot or alpha <= 0 then
				stop()
				return
			end
			prepare(mascotId)
			target = math.clamp(alpha, 0, 1)
			anchor, cycles, elapsed, contact, ovalBottom = pivot, beat, age, impact, bottom
			if not active then
				opacity = if age then target else 0
				local fadeRate = scene and scene.fadeRate
				if fadeRate and age and not Screen.reduceMotion then
					opacity *= 1 - math.exp(-fadeRate * age)
				end
				active = true
			end
		end,
		stop = stop,
		reset = reset,
		update = function(dt)
			local selected, pivot = scene, anchor
			if not active or not selected or not pivot then
				return
			end
			local still = Screen.reduceMotion
			opacity = if still
				then target
				else opacity + (target - opacity) * (1 - math.exp(-(selected.fadeRate or 14) * dt))
			if target == 0 and opacity <= 0.005 then
				clear()
				return
			end
			local size = root.AbsoluteSize
			local visible = opacity > 0.005 and size.X > 0 and size.Y > 0
			selected.canvas.root.Visible = visible
			if not visible then
				return
			end
			local motionChanged = still ~= selected.still
			if motionChanged then
				for _, frame in selected.canvas.moving do
					frame.Visible = not still
				end
			end
			if not still then
				time = elapsed or (time + dt)
			end
			local offset = root.AbsolutePosition
			local stageBounds: Rect? = nil
			if still and stage then
				local topLeft = stage.AbsolutePosition - offset
				stageBounds = Rect.new(topLeft, topLeft + stage.AbsoluteSize)
			end
			if
				not still
				or motionChanged
				or size ~= selected.size
				or pivot ~= selected.anchor
				or ovalBottom ~= selected.ovalBottom
				or stageBounds ~= selected.stageBounds
			then
				local clock = if still then 0 else time
				local origin = pivot - offset
				local impact = if contact then contact - offset else nil
				selected.pose(
					size.X,
					size.Y,
					clock,
					cycles or clock * Kit.drumFrequency,
					still,
					origin.X,
					origin.Y,
					impact,
					if ovalBottom then ovalBottom - offset.Y else nil,
					stageBounds
				)
				selected.stageBounds = stageBounds
				selected.size, selected.still, selected.anchor, selected.ovalBottom =
					size, still, pivot, ovalBottom
			end
			selected.canvas.root.GroupTransparency = 1 - opacity
		end,
		activeCount = function()
			local selected = scene
			if selected and selected.canvas.root.Visible then
				return selected.count - (if selected.still then selected.dynamicCount else 0)
			end
			return 1
		end,
		destroy = function()
			reset()
			root:Destroy()
		end,
	}
end

return SkyTakeover
