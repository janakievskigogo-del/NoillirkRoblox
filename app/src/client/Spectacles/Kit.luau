--!strict
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local Kit = {}
local INK = Color3.fromHex("#0B0B12")
local CENTER = Vector2.new(0.5, 0.5)

export type Context = {
	back: Frame,
	front: Frame,
	def: any,
	rank: number,
	trail: { Color3 },
	reduceMotion: () -> boolean,
}
export type Recipe = { step: (number, number, number) -> (), rest: ((number) -> ())? }
export type WingSpec = {
	count: number,
	length: number,
	thick: number,
	spread: number,
	tilt: number,
	colors: { Color3 },
	tip: Color3,
	alpha: number?,
	tipAlpha: number?,
}
export type Wing = { pivot: Frame, feathers: { Frame }, angles: { number }, side: number }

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

local function aim(frame: Frame, x1: number, y1: number, x2: number, y2: number, thickness: number)
	local dx, dy = x2 - x1, y2 - y1
	frame.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	frame.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + thickness / 2, thickness)
	frame.Rotation = math.deg(math.atan2(dy, dx))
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
	aim(frame, a.X, a.Y, b.X, b.Y, width or 1)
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
			aim(segment, x + (i - 1) / n * length, lastY, x + u * length, nextY, thickness * (1 - 0.55 * u))
			lastY = nextY
		end
	end
	pose(0)
	return pose
end

function Kit.bolt(parent: Instance, points: { Vector2 }, color: Color3, thickness: number): Frame
	local bolt = Kit.group(parent, 0, 0)
	for i = 2, #points do
		Kit.link(bolt, points[i - 1], points[i], color, 0.65, thickness * 2.4)
		Kit.link(bolt, points[i - 1], points[i], color, 0.1, thickness)
	end
	return bolt
end

function Kit.flapWing(wing: Wing, clock: number, flap: number, ripple: number)
	wing.pivot.Rotation = wing.side * flap
	for i, feather in wing.feathers do
		local angle = wing.side * (wing.angles[i] + math.sin(clock * 3 - i * 0.45) * ripple)
		local reach = wing.side * feather.Size.X.Offset / 2
		local radians = math.rad(angle)
		feather.Position = UDim2.fromOffset(reach * math.cos(radians), reach * math.sin(radians))
		feather.Rotation = angle
	end
end

function Kit.featherWing(parent: Instance, x: number, y: number, side: number, spec: WingSpec): Wing
	local pivot = Kit.group(parent, x, y)
	local feathers, angles = {}, {}
	for i = 1, spec.count do
		local u = (i - 1) / math.max(1, spec.count - 1)
		local feather = rounded(
			pivot,
			0,
			0,
			spec.length * (1 - 0.45 * u ^ 1.4),
			spec.thick * (1 - 0.3 * u),
			Color3.new(1, 1, 1),
			0
		)
		Ui.make("UIGradient", {
			Rotation = if side > 0 then 0 else 180,
			Color = ColorSequence.new(spec.colors[(i - 1) % #spec.colors + 1], spec.tip),
			Transparency = NumberSequence.new(spec.alpha or 0, spec.tipAlpha or 0.35),
			Parent = feather,
		})
		if (spec.alpha or 0) < 0.3 then
			stroke(feather, INK, 1, 0.35)
		end
		feathers[i], angles[i] = feather, spec.tilt + (u - 0.5) * spec.spread
	end
	local wing = { pivot = pivot, feathers = feathers, angles = angles, side = side }
	Kit.flapWing(wing, 0, 0, 0)
	return wing
end

type Build = (Instance, number) -> Frame
type Budget = { particles: number, frames: number }
type Pool = {
	capacity: number,
	emit: ((Frame, number) -> ()) -> (),
	step: (number, (Frame, number, number) -> boolean?) -> (),
	clear: () -> (),
}

local function makePool(layer: Instance, capacity: number, build: Build, budget: Budget): Pool
	local frames: { Frame } = {}
	local active: { boolean } = {}
	for i = 1, math.min(capacity, budget.particles, budget.frames) do
		local frame = build(layer, i)
		local cost = 1
		for _, child in frame:GetDescendants() do
			if child:IsA("GuiObject") then
				cost += 1
			end
		end
		if cost > budget.frames then
			frame:Destroy()
			break
		end
		frame.Visible = false
		frames[i], active[i] = frame, false
		budget.frames -= cost
		budget.particles -= 1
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
			active[i], frames[i].Visible = true, true
		end,
		step = function(dt, fn)
			for i, frame in frames do
				if active[i] and fn(frame, i, dt) == false then
					active[i], frame.Visible = false, false
				end
			end
		end,
		clear = function()
			for i, frame in frames do
				active[i], frame.Visible = false, false
			end
			cursor = 1
		end,
	}
end

function Kit.pool(layer: Instance, capacity: number, build: Build): Pool
	return makePool(layer, capacity, build, { particles = 34, frames = 60 })
end

-- A fresh budget belongs to the equipped mascot, including pools on both of its layers.
function Kit.new(rank: number)
	local budget = { particles = math.min(34, 10 + rank * 3), frames = 60 }
	local pools: { Pool } = {}
	local streams: { (number, number, boolean) -> () } = {}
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
		lifetime: number
	)
		local sprites = pool(layer, count, build)
		local clock = 0
		local ages: { number } = {}
		local function seed(_frame: Frame, index: number)
			ages[index] = (index - 1) / sprites.capacity * lifetime
		end
		local function advance(frame: Frame, index: number, dt: number): boolean
			local age = (ages[index] + dt) % lifetime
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
	end
	local running = false
	local function updateParticles(dt: number, clock: number, enabled: boolean)
		if enabled then
			for _, update in streams do
				update(dt, clock, not running)
			end
		else
			for _, sprites in pools do
				sprites.clear()
			end
		end
		running = enabled
	end
	return setmetatable({ pool = pool, particles = particles }, { __index = Kit }), updateParticles
end

-- Recipes receive the drawing tools; the engine alone drives the particle clock.
export type Tools = typeof((Kit.new(1)))
return Kit
