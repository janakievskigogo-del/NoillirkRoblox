--!strict
local Pixel = require(script.Parent.Parent.Mascots.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local Kit = {}
local INK = Color3.fromHex("#0B0B12")
local CENTER = Vector2.new(0.5, 0.5)
local PARTICLE_LIMIT = 65
Kit.particleLimit = PARTICLE_LIMIT
-- Centerpiece TRUE NOILLIRK rigs need the headroom; particles stay capped by PARTICLE_LIMIT.
Kit.mascotLimit = 240
-- Transient launch effects (ghost afterimages, cloud kick) live in a container with the `LaunchFx`
-- attribute. They show only during the first moments of an ascent and get their own small allowance.
Kit.launchLimit = 48
Kit.drumFrequency = 1.6
Kit.drumStrikePhase = 0.19
-- Tung-Tung Sahur: one Italian brainrot every ~1.67 s, smashed at mid-cycle after a readable wind-up.
Kit.tungFrequency = 0.6
Kit.tungStrikePhase = 0.5

-- Tung-Tung's arm and bat angles (degrees) through one cycle. The arm hangs straight down at 0; the bat,
-- drawn pointing down from his fist, adds its own angle on top (-127 holds it up and out at about 45
-- degrees). Ready stance, a small anticipation dip, a high coil with the bat cocked back over his head and
-- a brief hold, a wide level smash with arm and bat fully extended (-90 / 0) on Kit.tungStrikePhase, a
-- follow-through across his body, then an eased return to the ready stance.
local TUNG_POSES = {
	{ 0, -8, -127 }, -- ready
	{ 0.16, -8, -127 },
	{ 0.24, 4, -118 }, -- anticipation dip
	{ 0.4, -150, -45 }, -- coiled high
	{ 0.44, -152, -48 }, -- hold
	{ 0.5, -90, 0 }, -- contact: level smash
	{ 0.64, 25, 15 }, -- follow-through
	{ 1, -8, -127 }, -- back to ready
}
function Kit.tungSwing(phase: number): (number, number)
	phase = phase % 1
	for i = 2, #TUNG_POSES do
		local a, b = TUNG_POSES[i - 1], TUNG_POSES[i]
		if phase <= b[1] then
			local u = (phase - a[1]) / math.max(b[1] - a[1], 1e-4)
			-- The smash accelerates into contact; every other move eases in and out.
			u = if b[1] == Kit.tungStrikePhase then u ^ 1.5 else u * u * (3 - 2 * u)
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
		end
	end
	return TUNG_POSES[1][2], TUNG_POSES[1][3]
end
Kit.astralFrequency = 1.64

export type FrameBudget = { reset: () -> (), claim: (number) -> boolean }

function Kit.guiCount(root: Instance): number
	local count = 0
	for _, child in root:GetDescendants() do
		if child:IsA("GuiObject") then
			count += 1
		end
	end
	return count
end

function Kit.frameBudget(limit: number): FrameBudget
	local remaining = limit
	return {
		reset = function()
			remaining = limit
		end,
		claim = function(count)
			if count > remaining then
				return false
			end
			remaining -= count
			return true
		end,
	}
end

export type FlightState = "idle" | "prep" | "ascent" | "sustain" | "decel" | "stop" | "settle"
export type Context = {
	back: Frame,
	front: Frame,
	body: Frame?,
	def: any,
	rank: number,
	trail: { Color3 },
	reduceMotion: () -> boolean,
	state: FlightState,
	phase: number,
	power: number,
	prep: number,
	brake: number,
	-- Seconds since the ascent ignited (after the wind-up), nil before ignition and while idle.
	launch: number?,
	-- True for a server-timed round ascent; false for the Shop CLIMB preview.
	timed: boolean?,
}
export type Recipe = {
	step: (number, number, number) -> (),
	rest: ((number) -> ())?,
	idleVisibility: number?,
	visibility: ((boolean) -> ())?,
	frequency: number?,
	fullSpeed: boolean?,
	bodyMotion: ((number, number) -> (number, number))?,
	afterBody: ((number, number) -> ())?,
	impactAnchor: (() -> Vector2)?,
}

export type EmitterConfig = {
	kind: "feather"
		| "ember"
		| "wisp"
		| "star"
		| "pollen"
		| "spark"
		| "crystal"
		| "comet"
		| "bubble"
		| "cloud",
	burstPhase: number,
	burstEvery: number,
	burst: number,
	trickle: number,
	direction: Vector2,
	speed: number,
	lifetime: number,
	size: number,
	offset: Vector2 | ((number) -> Vector2),
	stateScale: { [FlightState]: number }?,
	colors: { Color3 }?,
	layer: Frame?,
	spread: number?,
	speedRange: NumberRange?,
	gravity: number?,
}

-- Resolve a body anchor in the attached layers' stage-local coordinates.
function Kit.bodyAnchor(body: Frame?, target: string | Frame, layer: Frame, offset: Vector2?): () -> Vector2
	local anchor = if type(target) == "string" then body and body:FindFirstChild(target, true) else target
	if not anchor or not anchor:IsA("Frame") then
		return function()
			return Vector2.zero
		end
	end
	local part = anchor
	local stage = body and body.Parent
	local canvas = layer.Parent
	return function()
		local p = offset or Vector2.new(part.Position.X.Offset, part.Position.Y.Offset)
		local node = if offset then part else part.Parent
		while node and node ~= stage and node:IsA("GuiObject") do
			local zoom = node:FindFirstChildOfClass("UIScale")
			local size = Vector2.new(node.Size.X.Offset, node.Size.Y.Offset)
			local center = size * 0.5
			local angle = math.rad(node.Rotation)
			local c, s = math.cos(angle), math.sin(angle)
			local delta = p - center
			p = (
				Vector2.new(c * delta.X - s * delta.Y, s * delta.X + c * delta.Y)
				+ center
				- size * node.AnchorPoint
			)
					* (if zoom then zoom.Scale else 1)
				+ Vector2.new(node.Position.X.Offset, node.Position.Y.Offset)
			node = node.Parent
		end
		if canvas and canvas:IsA("GuiObject") then
			p -= Vector2.new(
				layer.Position.X.Offset + canvas.Position.X.Offset,
				layer.Position.Y.Offset + canvas.Position.Y.Offset
			)
		end
		return p
	end
end

local STATE_SCALE: { [FlightState]: number } = {
	idle = 0,
	prep = 0,
	ascent = 1,
	sustain = 0.66,
	decel = 0.3,
	stop = 0.12,
	settle = 0,
}

-- A positive shoulder angle sweeps toward the downstroke on either side.
function Kit.stroke(ctx: Context, delay: number?): number
	return -math.cos((ctx.phase - (delay or 0)) * math.pi * 2) * ctx.power
end

local function rounded(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	transparency: number
): Frame
	local frame = Screen.frame(parent, {
		AnchorPoint = CENTER,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
	})
	Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
	return frame
end

local function stroke(frame: Frame, color: Color3, thickness: number, transparency: number)
	local edge = Ui.stroke(color, thickness) :: UIStroke
	edge.Transparency = transparency
	edge.Parent = frame
end

function Kit.group(parent: Instance, x: number, y: number): Frame
	return Screen.frame(parent, { Size = UDim2.fromOffset(1, 1), Position = UDim2.fromOffset(x, y) })
end

function Kit.soft(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	transparency: number?
): Frame
	local baseTransparency = transparency or 0
	local frame = rounded(parent, x, y, w, h, color, baseTransparency)
	if baseTransparency < 0.3 then
		stroke(frame, INK, 1, 0.35)
	end
	return frame
end

function Kit.gradient(frame: Frame, base: Color3, tip: Color3, angle: number): UIGradient
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	return Ui.make("UIGradient", {
		Color = ColorSequence.new(base, tip),
		Rotation = angle,
		Parent = frame,
	})
end

function Kit.aim(frame: Frame, x1: number, y1: number, x2: number, y2: number, thickness: number)
	local dx, dy = x2 - x1, y2 - y1
	frame.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	frame.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + thickness / 2, thickness)
	frame.Rotation = math.deg(math.atan2(dy, dx))
end

-- Build before the body art so the same pool can trail the live rig in idle and climb.
function Kit.windLines(parent: Instance, count: number, tint: Color3)
	local lines: { { head: Frame, tail: Frame, length: number } } = {}
	local tailTint = tint:Lerp(Color3.fromHex("#7097AD"), 0.32)
	for i = 1, math.clamp(math.floor(count), 0, 5) do
		local length = 14 + (i * 7) % 12
		local head = Screen.frame(parent, {
			Name = "WindLine",
			AnchorPoint = CENTER,
			Size = UDim2.fromOffset(length, 2 + i % 2),
			BackgroundColor3 = tint,
			Visible = false,
		})
		local tail = Screen.frame(parent, {
			Name = "WindDash",
			AnchorPoint = CENTER,
			Size = UDim2.fromOffset(12, 2),
			BackgroundColor3 = tailTint,
			Visible = false,
		})
		lines[i] = { head = head, tail = tail, length = length }
	end

	local lastTime, distance = 0, 0
	return function(time: number, lift: number, travel: Vector2)
		local active = time > 0 and not Screen.reduceMotion
		local strength = math.clamp(lift, 0, 1)
		local dt = if lastTime > 0 then math.clamp(time - lastTime, 0, 1 / 15) else 0
		lastTime = if active then time else 0
		distance = (distance + dt * (0.27 + 0.91 * strength)) % 1
		local forward = travel.Unit
		local sideways = Vector2.new(-forward.Y, forward.X)
		local angle = math.deg(math.atan2(forward.Y, forward.X))
		local density = math.min(2, #lines) + math.max(0, #lines - 2) * strength
		for i, line in lines do
			local phase = (distance + (i - 0.5) / #lines) % 1
			local opacity = math.sin(math.pi * phase) ^ 2
				* (0.24 + 0.49 * strength)
				* math.clamp(density - i + 1, 0, 1)
			local visible = active and opacity > 0.008
			line.head.Visible, line.tail.Visible = visible, visible
			if visible then
				local lane = math.ceil(i / 2) * (if i % 2 == 0 then -13 else 13)
				local point = forward * (36 - 72 * phase) + sideways * lane
				local dash = point - forward * (line.length / 2 + 9)
				line.head.Position = UDim2.fromOffset(math.round(point.X), math.round(point.Y))
				line.tail.Position = UDim2.fromOffset(math.round(dash.X), math.round(dash.Y))
				line.head.Rotation, line.tail.Rotation = angle, angle
				line.head.BackgroundTransparency = 1 - opacity
				line.tail.BackgroundTransparency = 1 - opacity * 0.66
			end
		end
	end
end

function Kit.link(
	parent: Instance,
	a: Vector2,
	b: Vector2,
	color: Color3,
	transparency: number,
	width: number?
): Frame
	local frame = rounded(parent, 0, 0, 1, 1, color, transparency)
	Kit.aim(frame, a.X, a.Y, b.X, b.Y, width or 1)
	return frame
end

function Kit.ring(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	thickness: number,
	transparency: number?
): Frame
	local frame = rounded(parent, x, y, w, h, color, 1)
	stroke(frame, color, thickness, transparency or 0)
	return frame
end

function Kit.crescent(parent: Instance, x: number, y: number, size: number, color: Color3): Frame
	local moon = Kit.group(parent, x, y)
	local pieces = 14
	local radius = size * 0.39
	for i = 1, pieces do
		local u = (i - 0.5) / pieces
		local angle = math.rad(58 + u * 244)
		local width = size * 0.23 * math.sin(u * math.pi)
		local segment = Kit.soft(
			moon,
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			width,
			size * 0.17,
			color,
			0.32
		)
		segment.Rotation = math.deg(angle)
	end
	return moon
end

function Kit.ribbon(
	parent: Instance,
	x: number,
	y: number,
	length: number,
	amplitude: number,
	thickness: number,
	color: Color3,
	count: number?
): (number) -> ()
	local segments: { Frame } = {}
	local n = count or 8
	for i = 1, n do
		segments[i] = rounded(parent, 0, 0, 1, 1, color, 0.3)
	end
	local function pose(phase: number)
		local lastY = y + math.sin(phase) * amplitude
		for i, segment in segments do
			local u = i / n
			local nextY = y + math.sin(phase + u * math.pi * 2) * amplitude
			Kit.aim(
				segment,
				x + (i - 1) / n * length,
				lastY,
				x + u * length,
				nextY,
				thickness * (1 - 0.55 * u)
			)
			lastY = nextY
		end
	end
	pose(0)
	return pose
end

function Kit.arc(parent: Instance, count: number, tint: Color3, transparency: number)
	local segments: { Frame } = {}
	for i = 1, count do
		segments[i] = rounded(parent, 0, 0, 1, 1, tint, transparency)
	end
	return function(x: number, y: number, rx: number, ry: number, first: number, last: number, width: number)
		local previous = first
		for i, frame in segments do
			local angle = first + (last - first) * i / count
			Kit.aim(
				frame,
				x + math.cos(previous) * rx,
				y + math.sin(previous) * ry,
				x + math.cos(angle) * rx,
				y + math.sin(angle) * ry,
				width * (1 - (i - 1) / count * 0.68)
			)
			previous = angle
		end
	end
end

function Kit.taperedRibbon(parent: Instance, count: number, tints: { Color3 }, name: string)
	local segments: { Frame } = {}
	for i = 1, count do
		segments[i] = Screen.frame(parent, {
			Name = name,
			AnchorPoint = CENTER,
			BackgroundColor3 = tints[(i - 1) % #tints + 1],
		})
	end
	return function(point: (number) -> Vector2, thickness: number, opacity: number)
		local previous = point(0)
		for i, segment in segments do
			local nextPoint = point(i / count)
			local taper = math.sin(math.pi * (i - 0.5) / count) ^ 0.62
			Kit.aim(segment, previous.X, previous.Y, nextPoint.X, nextPoint.Y, math.max(1, thickness * taper))
			segment.BackgroundTransparency = 1 - opacity * taper
			previous = nextPoint
		end
	end
end

function Kit.risingRibbon(
	draw: ((number) -> Vector2, number, number) -> (),
	origin: Vector2,
	width: number,
	height: number,
	thickness: number,
	life: number
)
	local fade = math.clamp(math.min(life / 0.19, (1 - life) / 0.21), 0, 1)
	local swell = life * life * (3 - 2 * life)
	draw(function(u)
		return origin
			+ Vector2.new(
				width * (u - 0.5 + math.sin(life * math.pi * 2) * 0.09),
				height * (0.48 - swell + 0.22 * math.sin(u * math.pi * 2 + life * math.pi) - u * 0.20)
			)
	end, thickness * (1 - 0.42 * life), 0.75 * fade * fade * (3 - 2 * fade))
end

local emberColors = {
	Color3.fromHex("#FEF08A"),
	Color3.fromHex("#FFB22E"),
	Color3.fromHex("#F97316"),
	Color3.fromHex("#DC2626"),
}
local emberCore = Color3.fromHex("#FFFFFF")

function Kit.ember(parent: Instance): Frame
	return Screen.frame(parent, { Name = "PhoenixEmber", AnchorPoint = CENTER, BackgroundTransparency = 1 })
end

function Kit.poseEmber(
	frame: Frame,
	origin: Vector2,
	life: number,
	seconds: number,
	seed: number,
	speed: number,
	size: number,
	tongue: boolean
)
	local heat = 1 + life * (#emberColors - 1)
	local band = math.min(math.floor(heat), #emberColors - 1)
	local flicker = 0.91 + 0.09 * math.sin(seconds * 17 + seed)
	local sway = (math.sin(seconds * 5 + seed) - math.sin(seed)) * (4 + size)
	local fade = math.clamp(math.min(life / 0.09, (1 - life) / 0.22), 0, 1)
	local opacity = fade * fade * (3 - 2 * fade) * flicker
	local cell = math.clamp(math.round(size * (1 - life * 0.26) * flicker), 3, 9)
	local tint = emberColors[band]:Lerp(emberColors[band + 1], heat - band)
	frame.BackgroundColor3 = if tongue then tint:Lerp(emberCore, 0.8 * math.max(0, 1 - life / 0.12)) else tint
	frame.BackgroundTransparency = 1 - opacity
	frame.Position = UDim2.fromOffset(math.round(origin.X + sway), math.round(origin.Y - seconds * speed))
	local width = if tongue then math.clamp(math.floor(cell / 2), 3, 4) else cell
	frame.Size = UDim2.fromOffset(width, if tongue then width * 2 else width)
	frame.Rotation = math.round(sway * 0.7)
end

-- Pixel clouds are drawn as scanline sprites: each row of coloured pixels is one frame
-- with a hard-stop gradient, so a whole cloud costs only a handful of GUI objects.
local CLOUD_PALETTE = {
	o = Color3.fromHex("#536277"),
	w = Color3.fromHex("#FFFFFF"),
	m = Color3.fromHex("#CBD5E1"),
	s = Color3.fromHex("#94A3B8"),
}

local function cloudSprite(
	parent: Instance,
	name: string,
	rows: { string },
	palette: { [string]: Color3 },
	depth: number
): Frame
	local holder, part = Pixel.rig(parent, "#FFFFFF", "#94A3B8", "#FFFFFF", "#CBD5E1", nil, {
		palette = palette,
		outline = INK,
	}, "scanlines")
	local sprite = part(0, 0, rows, 0)
	sprite.Name = name
	sprite.ZIndex = depth
	local width, height = #rows[1] * 3, #rows * 3
	for _, strip in sprite:GetChildren() do
		if strip:IsA("Frame") then
			strip.Position =
				UDim2.fromScale(strip.Position.X.Offset / width, strip.Position.Y.Offset / height)
			strip.Size = UDim2.fromScale(strip.Size.X.Offset / width, strip.Size.Y.Offset / height)
			strip.ZIndex = depth
		end
	end
	sprite.Parent = parent
	holder:Destroy()
	return sprite
end
-- Scale-relative scanline cloud: size the returned frame and every strip follows.
Kit.cloudSprite = cloudSprite
Kit.cloudPalette = CLOUD_PALETTE

function Kit.pixelCrescent(parent: Instance, strips: number, tilt: number)
	local pale, gold = Color3.fromHex("#FEF9C3"), Color3.fromHex("#FACC15")
	local bands: { Frame } = {}
	for i = 1, strips do
		bands[i] = Screen.frame(parent, {
			AnchorPoint = CENTER,
			BackgroundColor3 = pale:Lerp(gold, (i - 1) / (strips - 1)),
			BackgroundTransparency = 0,
			Rotation = tilt,
		})
	end
	local angle = math.rad(tilt)
	local sine, cosine = math.sin(angle), math.cos(angle)
	return function(x: number, y: number, diameter: number)
		local radius = diameter / 2
		for i, band in bands do
			local row = (i - (strips + 1) / 2) / (strips / 2)
			local outer = math.sqrt(1 - row * row) * radius
			local inner = math.sqrt(math.max(0, 0.92 ^ 2 - (row + 0.24) ^ 2)) * radius
			local cut = if inner > 0 then math.clamp(radius * 0.45 - inner, -outer, outer) else outer
			local dx, dy = (cut - outer) / 2, row * radius
			band.Visible = cut > -outer
			band.Position = UDim2.fromOffset(
				math.round(x + dx * cosine - dy * sine),
				math.round(y + dx * sine + dy * cosine)
			)
			band.Size =
				UDim2.fromOffset(math.max(1, math.round(cut + outer)), math.round(diameter / strips + 0.5))
		end
	end
end

function Kit.bolt(parent: Instance, points: { Vector2 }, color: Color3, thickness: number): Frame
	local bolt = Kit.group(parent, 0, 0)
	for i = 2, #points do
		Kit.link(bolt, points[i - 1], points[i], color, 0.65, thickness * 2.4)
		Kit.link(bolt, points[i - 1], points[i], color, 0.1, thickness)
	end
	return bolt
end

type Build = (Instance, number) -> Frame
type Budget = { frames: number, active: number }
type Pool = {
	capacity: number,
	emit: ((Frame, number) -> ()) -> (),
	step: (number, (Frame, number, number) -> boolean?) -> (),
	clear: () -> (),
}

local function makePool(layer: Instance, capacity: number, build: Build, budget: Budget): Pool
	local frames: { Frame } = {}
	local active: { boolean } = {}
	local costs: { number } = {}
	for i = 1, math.min(capacity, budget.frames) do
		local frame = build(layer, i)
		local cost = 1 + Kit.guiCount(frame)
		if cost > budget.frames then
			frame:Destroy()
			break
		end
		frame.Visible = false
		frames[i], active[i] = frame, false
		costs[i] = cost
		budget.frames -= cost
	end
	local cursor = 1
	return {
		capacity = #frames,
		emit = function(init)
			if #frames == 0 then
				return
			end
			local i = cursor
			cursor = i % #frames + 1
			init(frames[i], i)
			if not active[i] then
				budget.active += costs[i]
			end
			active[i], frames[i].Visible = true, true
		end,
		step = function(dt, fn)
			for i, frame in frames do
				if active[i] and fn(frame, i, dt) == false then
					active[i], frame.Visible = false, false
					budget.active -= costs[i]
				end
			end
		end,
		clear = function()
			for i, frame in frames do
				if active[i] then
					budget.active -= costs[i]
				end
				active[i], frame.Visible = false, false
			end
			cursor = 1
		end,
	}
end

function Kit.pool(layer: Instance, capacity: number, build: Build): Pool
	return makePool(layer, capacity, build, { frames = PARTICLE_LIMIT, active = 0 })
end

local SPRITE_ROWS = {
	feather = { Vector2.new(2, 1), Vector2.new(3, 1), Vector2.new(1, 1) },
	ember = { Vector2.new(1, 2), Vector2.new(2, 1) },
	wisp = { Vector2.new(1, 1), Vector2.new(2, 1), Vector2.new(1, 2) },
	star = { Vector2.new(1, 1), Vector2.new(3, 1), Vector2.new(1, 1) },
	pollen = { Vector2.new(1, 1) },
	spark = { Vector2.new(1, 1), Vector2.new(2, 1), Vector2.new(1, 1) },
	crystal = { Vector2.new(1, 1), Vector2.new(2, 3), Vector2.new(1, 1) },
	comet = { Vector2.new(1, 1), Vector2.new(2, 1), Vector2.new(3, 1), Vector2.new(1, 1) },
	bubble = { Vector2.new(1, 1), Vector2.new(3, 1), Vector2.new(1, 1) },
	cloud = { Vector2.new(2, 1), Vector2.new(4, 1), Vector2.new(5, 1), Vector2.new(3, 1) },
}
type Sprite = {
	rows: { Frame },
	halo: UIStroke?,
	scale: UIScale,
	age: number,
	origin: Vector2,
	velocity: Vector2,
	spin: number,
}

-- Both layers share one budget. A compound sprite also spends a slot for each of its GUI children.
function Kit.new(ctx: Context)
	local budget = { frames = PARTICLE_LIMIT, active = 0 }
	local pools: { Pool } = {}
	local streams: { (number, number, boolean) -> () } = {}
	local emitters: { (number, boolean) -> () } = {}
	local pending: { () -> () } = {}
	local function pool(layer: Instance, capacity: number, build: Build): Pool
		local result = makePool(layer, capacity, build, budget)
		table.insert(pools, result)
		return result
	end
	local function particles(
		layer: Instance,
		count: number,
		build: Build,
		pose: (Frame, number, number, number) -> (),
		lifetime: number,
		spawn: ((number) -> ())?
	)
		table.insert(pending, function()
			local sprites = pool(layer, count, build)
			local clock = 0
			local ages: { number } = {}
			local function seed(_frame: Frame, index: number)
				ages[index] = (index - 1) / sprites.capacity * lifetime
				if spawn then
					spawn(index)
				end
			end
			local function advance(frame: Frame, index: number, dt: number): boolean
				local elapsed = ages[index] + dt
				local age = elapsed % lifetime
				if spawn and elapsed >= lifetime then
					spawn(index)
				end
				ages[index] = age
				pose(frame, index, age / lifetime, clock)
				return true
			end
			table.insert(streams, function(dt, time, start)
				clock = time
				if start then
					for _ = 1, sprites.capacity do
						sprites.emit(seed)
					end
				end
				sprites.step(dt, advance)
			end)
		end)
	end
	local function buildEmitter(config: EmitterConfig)
		local lifetime = math.max(0.05, config.lifetime)
		local every = math.max(1, math.round(config.burstEvery))
		local downstroke = config.burstPhase % 1
		local shape = SPRITE_ROWS[config.kind]
		local cell = math.max(1, math.round(config.size / 3))
		local colors = if config.colors and #config.colors > 0 then config.colors else ctx.trail
		local direction = if config.direction.Magnitude > 0 then config.direction.Unit else Vector2.new(0, 1)
		local bank = Vector2.new(direction.Y, -direction.X)
		local sprites: { Sprite } = {}
		local capacity = math.ceil(config.burst * 2 + config.trickle * lifetime)
		local particlesPool = pool(config.layer or ctx.back, capacity, function(parent, index)
			local root = Kit.group(parent, 0, 0)
			local rows: { Frame } = {}
			local color = colors[(index - 1) % #colors + 1]
			if config.kind == "cloud" then
				-- A 1px ink outline sits behind the white puff rows.
				local oy = 0
				for _, size in shape do
					table.insert(
						rows,
						Screen.frame(root, {
							Position = UDim2.fromOffset(-math.floor(size.X * cell / 2) - 1, oy - 1),
							Size = UDim2.fromOffset(size.X * cell + 2, size.Y * cell + 2),
							BackgroundColor3 = Color3.fromHex("#3B4B6B"),
						})
					)
					oy += size.Y * cell
				end
			end
			local y = 0
			for i, size in shape do
				table.insert(
					rows,
					Screen.frame(root, {
						Position = UDim2.fromOffset(-math.floor(size.X * cell / 2), y),
						Size = UDim2.fromOffset(size.X * cell, size.Y * cell),
						BackgroundColor3 = if config.kind == "cloud"
							then color
							elseif i == 1 then color:Lerp(Color3.new(1, 1, 1), 0.4)
							else color,
					})
				)
				y += size.Y * cell
			end
			local halo: UIStroke? = nil
			if config.kind == "bubble" then
				local bubble = Kit.ring(root, 0, y * 0.5, cell * 5, cell * 5, color, 1, 0.25)
				halo = bubble:FindFirstChildOfClass("UIStroke")
			end
			sprites[index] = {
				rows = rows,
				halo = halo,
				scale = Ui.make("UIScale", { Parent = root }),
				age = 0,
				origin = Vector2.zero,
				velocity = Vector2.zero,
				spin = 0,
			}
			return root
		end)
		local serial, strokes, trickle = 0, 0, 0
		local previousPhase: number? = nil
		local offset = config.offset
		local function emit(frame: Frame, index: number)
			serial += 1
			local sprite = sprites[index]
			local spread = math.sin(serial * 2.39996)
			sprite.age = 0
			sprite.origin = if type(offset) == "function" then offset(serial) else offset
			local range = config.speedRange
			local speed = if range
				then range.Min + (range.Max - range.Min) * (serial % 7 / 6)
				else config.speed * (0.84 + serial % 5 * 0.08)
			local heading = direction + bank * spread * (config.spread or 0.34)
			sprite.velocity = (if range then heading.Unit else heading) * speed
			sprite.spin = spread * 96
			frame.Position = UDim2.fromOffset(sprite.origin.X, sprite.origin.Y)
			frame.Rotation = spread * 25
			sprite.scale.Scale = 1
			for _, row in sprite.rows do
				row.BackgroundTransparency = if config.kind == "cloud" then 0 else 0.1
			end
			if sprite.halo then
				sprite.halo.Transparency = 0.25
			end
		end
		local function advance(frame: Frame, index: number, dt: number): boolean
			local sprite = sprites[index]
			sprite.age += dt
			local life = sprite.age / lifetime
			if life >= 1 then
				return false
			end
			local position = sprite.origin
				+ sprite.velocity * sprite.age
				+ Vector2.new(0, (config.gravity or 16) * sprite.age ^ 2)
			frame.Position = UDim2.fromOffset(math.round(position.X), math.round(position.Y))
			frame.Rotation += sprite.spin * dt
			sprite.scale.Scale = 1 - life * 0.55
			for _, row in sprite.rows do
				row.BackgroundTransparency = if config.kind == "cloud"
					then math.max(0, (life - 0.35) / 0.65)
					else 0.1 + 0.9 * life
			end
			if sprite.halo then
				sprite.halo.Transparency = 0.25 + 0.75 * life
			end
			return true
		end
		table.insert(emitters, function(dt, enabled)
			if not enabled then
				previousPhase, strokes, trickle = nil, 0, 0
				return
			end
			particlesPool.step(dt, advance)
			local phase, previous = ctx.phase, previousPhase
			previousPhase = phase
			local scale = if ctx.state == "idle" or ctx.state == "settle"
				then 0
				else (config.stateScale and config.stateScale[ctx.state]) or STATE_SCALE[ctx.state]
			if scale <= 0 then
				trickle = 0
				return
			end
			local crossed = previous ~= nil
				and (
					(previous < downstroke and (phase >= downstroke or phase < previous))
					or (phase < previous and phase >= downstroke)
				)
			if crossed then
				strokes += 1
				if (strokes - 1) % every == 0 then
					for _ = 1, math.round(config.burst * scale) do
						particlesPool.emit(emit)
					end
				end
			end
			trickle += config.trickle * scale * dt
			while trickle >= 1 do
				particlesPool.emit(emit)
				trickle -= 1
			end
		end)
	end
	local particleSlots = PARTICLE_LIMIT
	local function finish(limit: number)
		particleSlots = math.clamp(limit, 0, PARTICLE_LIMIT)
		budget.frames = math.min(budget.frames, particleSlots)
		for i, build in pending do
			local remaining = budget.frames
			local share = math.ceil(remaining / (#pending - i + 1))
			budget.frames = share
			build()
			budget.frames += remaining - share
		end
		table.clear(pending)
	end
	local running = false
	local function updateParticles(dt: number, clock: number, enabled: boolean)
		if enabled then
			for _, update in streams do
				update(dt, clock, not running)
			end
		elseif running then
			for _, sprites in pools do
				sprites.clear()
			end
		end
		for _, update in emitters do
			update(dt, enabled)
		end
		running = enabled
	end
	local function remainingParticleBudget(): number
		return particleSlots - budget.active
	end
	local function emitter(config: EmitterConfig)
		table.insert(pending, function()
			buildEmitter(config)
		end)
	end
	local function activeParticleCount(): number
		return budget.active
	end
	return setmetatable({ pool = pool, particles = particles, emitter = emitter }, { __index = Kit }),
		updateParticles,
		remainingParticleBudget,
		finish,
		activeParticleCount
end

-- Recipes receive the drawing tools; the engine alone drives the particle clock.
export type Tools = typeof((Kit.new(nil :: any)))
return Kit
