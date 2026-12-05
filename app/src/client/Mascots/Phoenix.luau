--!strict
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local PALETTE: { [string]: Color3 } = {
	o = Color3.fromHex("#3A0A06"),
	d = Color3.fromHex("#8E1414"),
	r = Color3.fromHex("#D9301C"),
	f = Color3.fromHex("#F26B1D"),
	a = Color3.fromHex("#FFA21F"),
	y = Color3.fromHex("#FFD23F"),
	w = Color3.fromHex("#FFF3A0"),
}

-- Trace of the reference's raised right wing. The gold leading edge climbs from the breast
-- into a hook, and the red primaries radiate around it. Both joints share the feather rows
-- around the wrist so the gold seam remains covered throughout the flap.
local PRIMARIES = {
	".....d.......................",
	".....oo......................",
	"......offo...d...............",
	".......oaffo.oo..............",
	".........oafo.oo...d.........",
	".........oaaffro..oo.........",
	"..........oaaffo.oro.........",
	"...........oaafdodro.........",
	"...........oyafrrdrro........",
	"...........oyyarrdffddo......",
	"...........oyyyfffffrdro.....",
	"...........oyyyfffffrdrro....",
	"...........oyaaaaaafrdrro....",
	"..........oyyyaaaafforrddo...",
	"..........oyyyyaafffrfrro.oo.",
	".........owwaaaaffafffffddro.",
	"........oyyyyffaaafffffdrfo..",
	".......oyyyyfaaaafffrrrfo....",
	"......oyyaaaaaaaffffffffrddo.",
	"......owyyffffaaaaaffffrdro..",
	".....oyyyaaaaaffffffrrrro....",
	".....owwaaaaaaaaafffaffrdddo.",
	"....oyyyfffaaaafffafdddrro...",
	"...oyyffaaaaffaaaafrrrro.....",
	"..oyaaafaaafffffffffrrddddo..",
	"oyyaffayaffffffffffffrrro....",
	"yafffaaafffffrffffrrdo.......",
	"fffaaaafffffffffrrrrrddo.....",
	"..faaaaafffafdrfrrrro........",
	"..ffffffffrfffdo.............",
	"..fffffrfffrrrfrfrrdo........",
	"..frrrrrrfrrrdofro...........",
	"..frdrrdrrdddro..............",
	"..drddroo....................",
	"....o........................",
}
local COVERTS = {
	"........oyyffa",
	".......oyaaafa",
	".....oyyaffaya",
	"..oyyyafffaaaf",
	".oyaffffaaaaff",
	".offfaffaafaaf",
	".offffafffffff",
	"..offrffffrfrf",
	"..offrffrrrrfr",
	"..orrdrfrdrrdr",
	"..ofrdddrddroo",
	".....r...o....",
}
local HEAD = {
	"..............fo.fo..",
	"..........offofafr...",
	".......oofaaayfroo.fo",
	"...oooyyyyyaaffffafo.",
	".oaywyoyyaafffrrdoo..",
	"ooyyoyyyaaafffrf.do.",
	"..ooaayyaaaffffrfo...",
	"....oayyaaffrrdoo....",
	".....oyyaaafffrfo....",
	".....oywyaaafroo.....",
	"....oywwyyaffo.......",
	"....owwwyyyafo.......",
	"...owwwyyaayao.......",
}
local CHEST = {
	"....oywyywo....",
	"..oaywwyywayo..",
	".oayywwyywyao.",
	".oywyyywyyyyao.",
	"oyywwyywyyyaao",
	"oayywyyyyyyaao",
	"oaywyywwyyyafo",
	"ofaywwayyyaffo",
	"ofayyayyyaafro",
	".ofaywyyyaafro.",
	".orafayaaafro.",
	"..offayaffdo..",
	"..oyaaffaayyo..",
	".oywyfrrfawyfo.",
	".oayyao.oayyao.",
	"..oayo...oyao..",
	"...oo.....oo...",
}
local TALONS = {
	"..oyaao...oaayo..",
	"..oyao.....oayo..",
	".oyaoo.....ooayo.",
	"oyyaao.....oaayyo",
	"oy.oao.....oao.yo",
	".o..o.......o..o.",
	"....o.......o....",
}

local WING_X, WING_Y, WING_ROW_HEIGHT = 9, -128, 5
local HALF = Vector2.new(0.5, 0.5)
local function turn(point: Vector2, degrees: number): Vector2
	local angle = math.rad(degrees)
	local c, s = math.cos(angle), math.sin(angle)
	return Vector2.new(point.X * c - point.Y * s, point.X * s + point.Y * c)
end

-- Rest knots in pixels from the rump. The outer flames flick back towards their source,
-- and the long lower plume curls up to the right around a bright eye.
local RUMP = 44
local TAILS = {
	{ { -12, 0 }, { -19, 10 }, { -28, 17 }, { -39, 12 }, { -47, 12 }, { -52, 16 }, { -54, 22 } },
	{ { -9, 0 }, { -16, 13 }, { -27, 22 }, { -44, 27 }, { -53, 36 }, { -56, 46 }, { -52, 54 } },
	{ { -6, 0 }, { -10, 15 }, { -18, 29 }, { -28, 39 }, { -31, 51 }, { -27, 64 }, { -30, 71 } },
	{ { -2, 0 }, { -3, 15 }, { -7, 29 }, { -13, 44 }, { -12, 57 }, { -6, 68 }, { -4, 78 } },
	{ { 3, 0 }, { 4, 15 }, { 5, 29 }, { 6, 43 }, { 11, 54 }, { 23, 66 }, { 35, 76 }, { 47, 78 }, { 51, 71 } },
	{ { 7, 0 }, { 11, 15 }, { 18, 26 }, { 30, 34 }, { 43, 36 }, { 52, 42 }, { 56, 49 } },
	{ { 10, 0 }, { 16, 13 }, { 26, 20 }, { 37, 24 }, { 48, 19 }, { 57, 18 }, { 60, 24 } },
}
type Segment = { frame: Frame, gradient: UIGradient, pattern: string, width: number }
type Tail = { strips: { Segment }, points: { Vector2 } }

local gradients: { [string]: { [number]: ColorSequence } } = {}
local function tailColor(pattern: string, width: number): ColorSequence
	local cache = gradients[pattern]
	if not cache then
		cache = {}
		gradients[pattern] = cache
	end
	local sequence = cache[width]
	if not sequence then
		local edges = { 0, 1, 2, width - 2, width - 1, width }
		local keys: { ColorSequenceKeypoint } = {}
		for i = 1, #pattern do
			local tint = PALETTE[pattern:sub(i, i)]
			table.insert(keys, ColorSequenceKeypoint.new(edges[i] / width, tint))
			local offset = edges[i + 1] - (if i == #pattern then 0 else 0.01)
			table.insert(keys, ColorSequenceKeypoint.new(offset / width, tint))
		end
		sequence = ColorSequence.new(keys)
		cache[width] = sequence
	end
	return sequence
end

local function poseTail(tail: Tail, index: number, clock: number, power: number)
	local strips, points = tail.strips, tail.points
	local phase = index * 1.71 - clock * (2.25 + index * 0.19)
	local previous = points[1]
	for i, strip in strips do
		local u = i / #strips
		local wave = if clock == 0 then 0 else (2.8 + 2 * power) * u * math.sin(i * 0.88 + phase)
		local nextPoint = points[i + 1] + Vector2.new(wave, wave * 0.35)
		local delta = nextPoint - previous
		local center = (nextPoint + previous) / 2
		local base = if index == 5 then 14 else 10
		local flare = if index == 5 and (i == 5 or i == 6) then 3 else 0
		local width = math.round(base - (base - 5) * u ^ 1.6 + flare)
		strip.frame.Position = UDim2.fromOffset(center.X, center.Y)
		strip.frame.Size =
			UDim2.fromOffset(delta.Magnitude + (if i == #strips then 1 else width * 0.5), width)
		strip.frame.Rotation = math.deg(math.atan2(delta.Y, delta.X))
		if width ~= strip.width then
			strip.gradient.Color = tailColor(strip.pattern, width)
			strip.width = width
		end
		previous = nextPoint
	end
end

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F26B1D", "#8E1414", "#FFF3A0", "#FFD23F", nil, {
		outline = PALETTE.o,
		palette = PALETTE,
	}, "scanlines")

	local tails: { Tail } = {}
	for _, index in { 1, 7, 2, 6, 3, 4, 5 } do
		local knots = TAILS[index]
		local first = knots[1]
		local root = Screen.frame(model, {
			Name = "TailPlume" .. index,
			Position = UDim2.fromOffset(first[1], RUMP),
			Size = UDim2.fromOffset(0, 0),
		})
		local points, strips = {}, {}
		for i, knot in knots do
			points[i] = Vector2.new(knot[1] - first[1], knot[2])
		end
		-- Draw back from the tip so each following segment covers the dark joint under it.
		for i = #knots - 1, 1, -1 do
			local frame = Screen.frame(root, {
				Name = "Ribbon" .. i,
				AnchorPoint = HALF,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0,
			})
			local pattern = if index == 5 and i == 5
				then "ofayo"
				elseif index == 5 and i == 6 then "ofyao"
				elseif i == #knots - 1 then "odfao"
				else "orfao"
			local gradient: UIGradient = Ui.make("UIGradient", { Rotation = 90, Parent = frame })
			strips[i] = { frame = frame, gradient = gradient, pattern = pattern, width = 0 }
			if index == 5 and i == 6 then
				for row = -1, 1 do
					Screen.frame(frame, {
						Name = "TailEyespot",
						Position = UDim2.fromOffset(8 + row * 2, 5 + row * 2),
						AnchorPoint = HALF,
						Size = UDim2.fromOffset(if row == 0 then 8 else 5, 2),
						BackgroundColor3 = if row == 0
							then PALETTE.w
							elseif row < 0 then PALETTE.y
							else PALETTE.a,
						BackgroundTransparency = 0,
					})
				end
			end
		end
		local tail = { strips = strips, points = points }
		tails[index] = tail
		poseTail(tail, index, 0, 0)
	end

	local wings = {}
	for _, side in { -1, 1 } do
		local function layer(rows: { string }, x: number, first: number): Frame
			if side < 0 then
				local mirrored = table.create(#rows)
				for i, row in rows do
					mirrored[i] = string.reverse(row)
				end
				x = -x - #rows[1] * 3
				rows = mirrored
			end
			local wing = part(x, WING_Y + first * WING_ROW_HEIGHT, rows, 0)
			wing.Size = UDim2.fromOffset(0, 0)
			for _, child in wing:GetChildren() do
				if child:IsA("Frame") then
					child.Position = UDim2.fromOffset(
						child.Position.X.Offset,
						child.Position.Y.Offset / 3 * WING_ROW_HEIGHT
					)
					child.Size = UDim2.fromOffset(child.Size.X.Offset, WING_ROW_HEIGHT)
				end
			end
			return wing
		end
		local shoulder, wrist = Vector2.new(14 * side, 17), Vector2.new(45 * side, -6)
		local outer = Pixel.hinge(layer(PRIMARIES, WING_X + 15, 0), wrist.X, wrist.Y, true)
		local arm = Pixel.hinge(layer(COVERTS, WING_X, 23), shoulder.X, shoulder.Y, true)
		local name = if side < 0 then "LeftWing" else "RightWing"
		arm.Name, outer.Name = name, name .. "Outer"
		wings[side] = { arm = arm, outer = outer, shoulder = shoulder, wrist = wrist }
	end

	local chest = part(-22, -9, CHEST, 0)
	chest.Name = "Chest"
	local feet = part(-25, 38, TALONS, 0)
	feet.Name = "Talons"
	local head = Pixel.hinge(part(-26, -43, HEAD, 0), -3, -10, true)
	head.Name = "Head"

	local licks = {}
	for i, origin in
		{
			Vector2.new(-47, -85),
			Vector2.new(47, -83),
			Vector2.new(-42, -63),
			Vector2.new(42, -64),
			Vector2.new(30, -49),
		}
	do
		local lick = Screen.frame(model, {
			Name = "FlameLick" .. i,
			Size = UDim2.fromOffset(3, 7),
			BackgroundColor3 = PALETTE.f,
			BackgroundTransparency = 0,
			Rotation = if origin.X < 0 then -19 else 19,
		})
		Screen.frame(lick, {
			Position = UDim2.fromOffset(if origin.X < 0 then 1 else -2, 2),
			Size = UDim2.fromOffset(4, 3),
			BackgroundColor3 = PALETTE.y,
			BackgroundTransparency = 0,
		})
		Ui.stroke(PALETTE.o, 1).Parent = lick
		licks[i] = { frame = lick, origin = origin }
	end

	-- Idle has no spectacle canvas. Reuse these small embers in the model, and hand the
	-- plume of rising sparks over to the attached spectacle as lift builds.
	local idleEmbers: { Frame } = {}
	for i = 1, 4 do
		idleEmbers[i] = Screen.frame(model, {
			Name = "IdleEmber",
			Size = UDim2.fromOffset(2 + i % 2, 2 + i % 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = if i % 2 == 0 then PALETTE.y else PALETTE.a,
			Visible = false,
		})
	end

	local rng = Random.new(1719)
	local glanceAt = rng:NextNumber(1.5, 4)
	local glanceStart, startAngle, targetAngle = 0, 0, 0
	local startX, targetX = 0, 0
	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			local cycle = if flight and flight.power > 0.001
				then flight.phase * math.pi * 2
				else t * math.pi * 0.95
			local power = math.max(lift, if flight then flight.power else 0)
			local beat = math.sin(cycle)
			local sweep = if clock == 0 then 0 else 5 * beat + 23 * power * (0.5 + 0.5 * beat)
			local bend = if clock == 0 then 0 else (math.sin(cycle - 0.78) - beat) * (2 + 10 * power)
			for side, wing in wings do
				local angle = side * sweep
				local wrist = wing.shoulder + turn(wing.wrist - wing.shoulder, angle)
				wing.arm.Rotation = angle
				wing.outer.Position = UDim2.fromOffset(wrist.X, wrist.Y)
				wing.outer.Rotation = angle + side * bend
			end

			if clock >= glanceAt then
				startAngle, startX = targetAngle, targetX
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				targetAngle, targetX = side * rng:NextNumber(8, 12), side * rng:NextNumber(2, 4)
				glanceStart, glanceAt = glanceAt, glanceAt + rng:NextNumber(1.5, 4)
			end
			local u = math.clamp((clock - glanceStart) / 0.34, 0, 1)
			local ease = if clock == 0 then 0 else u * u * (3 - 2 * u)
			local x = if clock == 0 then 0 else startX + (targetX - startX) * ease
			head.Position = UDim2.fromOffset(-3 + x, -10)
			head.Rotation = (if clock == 0 then 0 else startAngle + (targetAngle - startAngle) * ease)
				- flinch * 5
			model.Position = UDim2.fromOffset(0, math.sin(clock * 2) * 2 + flinch * 3)
			for i, tail in tails do
				poseTail(tail, i, clock, power)
			end
			for i, lick in licks do
				local phase = clock * (4 + i * 0.36) + i * 1.2
				local shift = if clock == 0 then 0 else math.sin(phase)
				lick.frame.Position = UDim2.fromOffset(lick.origin.X + 3 * shift, lick.origin.Y + 3 * shift)
				lick.frame.Visible = clock == 0 or math.sin(phase * 1.3) > -0.83
			end
			for i, ember in idleEmbers do
				local age = (clock * (0.62 + i * 0.06) + 0.25 * i) % 1
				ember.Visible = clock > 0 and power < 0.75
				ember.Position = UDim2.fromOffset((i - 2.5) * 15 + 5 * math.sin(age * 4 + i), 45 - 50 * age)
				ember.BackgroundTransparency = 1 - math.sin(math.pi * age) * (1 - power)
			end
		end, { model = model, crouch = 4, rise = 5, pitch = 0, stopPitch = 7 })
end
