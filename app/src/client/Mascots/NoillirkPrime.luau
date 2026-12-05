--!strict
-- Noillirk Prime faces forward, with mirrored seraphim wings and a long, plated S-coil.
local Pixel = require(script.Parent.Pixel)
local Plumage = require(script.Parent.Plumage)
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
local SEGMENTS = #SPINE - 1
local LIGHT = Vector3.new(-0.35, -0.75, 0.55).Unit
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
local ARM = Vector2.new(-0.74, -0.67).Unit
local SHOULDER = Vector2.new(24, 18)
local REACH = 13
local WAVE_AXIS = Vector2.new(1, 0.26)

type Sample = { point: Vector2, normal: Vector2, along: number, travel: number }

local function toPixels(cell: Vector2): Vector2
	return Vector2.new(LEFT + cell.X * CELL, TOP + cell.Y * CELL)
end

local function rotate(offset: Vector2, angle: number): Vector2
	local c, s = math.cos(angle), math.sin(angle)
	return Vector2.new(offset.X * c - offset.Y * s, offset.X * s + offset.Y * c)
end

local function sampleSpine(): { Sample }
	local points: { Vector2 } = {}
	local steps = 10
	for i = 1, SEGMENTS do
		local a, b = SPINE[math.max(1, i - 1)], SPINE[i]
		local c, d = SPINE[i + 1], SPINE[math.min(#SPINE, i + 2)]
		for step = 0, steps - 1 do
			local t = step / steps
			points[#points + 1] = b
				+ 0.5
					* ((c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ^ 2 + (3 * b - a - 3 * c + d) * t ^ 3)
		end
	end
	points[#points + 1] = SPINE[#SPINE]
	local samples, travel = {}, 0
	for i, point in points do
		local before, after = points[math.max(1, i - 1)], points[math.min(#points, i + 1)]
		local tangent = (after - before).Unit
		travel += (point - before).Magnitude
		samples[i] = {
			point = point,
			normal = Vector2.new(tangent.Y, -tangent.X),
			along = (i - 1) / steps,
			travel = travel,
		}
	end
	return samples
end

local function radius(along: number): number
	return 1.35 + 2.5 * (1 - (along / SEGMENTS) ^ 1.45)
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
local function sculptBody(): (Plumage.Grid, { { Sample? } })
	local samples = sampleSpine()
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
			local fin = (1 - (best.travel / 3.7) % 1) * 2 * (1 - best.along / SEGMENTS)
			if distance <= r then
				body.cells[y][x] = skin(side, r, best, x, y)
				owners[y][x] = best
			elseif side < 0 and best.along > 0.7 and best.along < SEGMENTS - 1 and distance < r + fin then
				body.cells[y][x] = if distance > r + fin - 0.7 then "g" else "v"
				owners[y][x] = best
			end
		end
	end
	local tip = samples[#samples]
	local back = (SPINE[#SPINE] - SPINE[#SPINE - 1]).Unit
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
	Plumage.outline(body, INK)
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

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#3B1F7A", "#1E1442", "#FFF7E6", "#FACC15", nil, {
		outline = PALETTE.o,
		palette = PALETTE,
	}, "scanlines")

	-- Center the anchor on Roblox's rotation pivot. Marker positions use the same pivot.
	local center = Vector2.one
	local function hinged(rows: { string }, at: Vector2, name: string): Frame
		local layer = Pixel.hinge(part(LEFT, TOP, rows, 0), at.X, at.Y, true)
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

	local function marker(layer: Frame, name: string, at: Vector2)
		Screen.frame(layer, { Name = name, Position = UDim2.fromOffset(at.X + center.X, at.Y + center.Y) })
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
	local featherTip = Vector2.new(-18.5, -15) * CELL
	marker(leftWing, "LeftWingTip", featherTip)
	marker(rightWing, "RightWingTip", Vector2.new(-featherTip.X, featherTip.Y))

	local body, owners = sculptBody()
	local segments: { Frame } = {}
	local pivots: { Vector2 } = {}
	local joints: { Vector2 } = {}
	local distance = { 0 }
	for i, point in SPINE do
		joints[i] = toPixels(point)
		if i > 1 then
			distance[i] = distance[i - 1] + (joints[i] - joints[i - 1]).Magnitude
		end
	end
	for i = SEGMENTS, 1, -1 do
		local slice = Plumage.grid(WIDTH, HEIGHT)
		for y = 1, HEIGHT do
			for x = 1, WIDTH do
				local glyph = body.cells[y][x]
				local owner = owners[y][x]
				if glyph == INK then
					for dy = -1, 1 do
						for dx = -1, 1 do
							local neighbor = owners[y + dy] and owners[y + dy][x + dx]
							if neighbor and neighbor.along >= i - 1.19 and neighbor.along <= i + 0.19 then
								owner = neighbor
							end
						end
					end
				end
				if owner and owner.along >= i - 1.19 and owner.along <= i + 0.19 then
					slice.cells[y][x] = glyph
				end
			end
		end
		local midpoint = (joints[i] + joints[i + 1]) * 0.5
		pivots[i] = Vector2.new(math.round(midpoint.X), math.round(midpoint.Y))
		segments[i] = hinged(Plumage.rows(slice), pivots[i], "Spine" .. i)
	end
	marker(segments[1], "LeftShoulder", leftSocket - pivots[1])
	marker(segments[1], "RightShoulder", rightSocket - pivots[1])
	marker(segments[5], "Coil", Vector2.zero)
	marker(segments[SEGMENTS], "Fluke", joints[#joints] - pivots[SEGMENTS])

	local face = Plumage.grid(WIDTH, HEIGHT)
	Plumage.stamp(face, 21, 4, HEAD)
	Plumage.outline(face, INK)
	local head = hinged(Plumage.rows(face), joints[1], "Head")
	local glints: { Frame } = {}
	for i, cell in { Vector2.new(21.5, 3.5), Vector2.new(38.5, 3.5) } do
		local at = toPixels(cell) - joints[1] + center
		glints[i] = Screen.frame(head, {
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
	local function poseLayer(layer: Frame, at: Vector2, angle: number)
		-- UDim offsets are integers. Keep the fractional socket position in the
		-- anchor of this 2 px pivot so both rigid wings meet the moving neck exactly.
		local pixel = Vector2.new(math.round(at.X), math.round(at.Y))
		layer.Position = UDim2.fromOffset(pixel.X, pixel.Y)
		layer.AnchorPoint = (center + pixel - at) / 2
		layer.Rotation = math.deg(angle)
	end

	local function pose(wave: number, amplitude: number, sweep: number, glow: number)
		for i, joint in joints do
			local s = distance[i] / distance[#joints]
			local offset = amplitude * (1 + 0.45 * s) * math.sin(2 * math.pi * 1.15 * s - wave)
			posedJoints[i] = joint + WAVE_AXIS * offset
		end
		local neck, tilt = pivots[1], 0
		for i, segment in segments do
			local a, b = posedJoints[i], posedJoints[i + 1]
			local rest, chord = joints[i + 1] - joints[i], b - a
			local angle = math.atan2(rest.X * chord.Y - rest.Y * chord.X, rest:Dot(chord))
			local midpoint = pivots[i] + (a + b - joints[i] - joints[i + 1]) * 0.5
			poseLayer(segment, midpoint, angle)
			if i == 1 then
				neck, tilt = midpoint, angle
			end
		end
		local counterSway = amplitude * math.sin(wave) * 0.40
		poseLayer(
			head,
			neck + rotate(joints[1] - pivots[1], tilt) + WAVE_AXIS * counterSway,
			tilt + math.rad(counterSway)
		)
		poseLayer(leftWing, neck + rotate(leftSocket - pivots[1], tilt), tilt + sweep)
		poseLayer(rightWing, neck + rotate(rightSocket - pivots[1], tilt), tilt - sweep)
		for i, glint in glints do
			glint.BackgroundTransparency = 1 - glow * (0.55 + 0.45 * math.sin(wave + i * 1.7))
		end
	end
	pose(0, 0, 0, 0)

	local wave, lastClock = 0, 0
	return model,
		Pixel.motion(function(_t, _energy, flinch, lift, _brake, flight, clock)
			if clock == 0 then
				pose(0, 0, 0, 0)
			else
				local power = if flight then flight.power else 0
				local strength = math.max(lift, power)
				wave += (clock - lastClock) * math.pi * 2 * (0.5 + 0.9 * strength)
				local sweep = math.rad((7 + 20 * strength) * math.sin(wave) + 4 * lift)
				pose(wave, 3.2 + 3.8 * strength, sweep, 0.65 + 0.35 * lift)
				lastClock = clock
			end
			model.Position = UDim2.fromOffset(0, math.sin(clock * 1.6) * 2.5 - 3 * lift + 4 * flinch)
			model.Rotation = -4 * lift + 6 * flinch
		end, { model = model, crouch = 4, rise = 5, pitch = -5, stopPitch = 10 })
end
