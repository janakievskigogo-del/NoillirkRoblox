--!strict

-- Time, band center relative to viewport center, viewport height, lightning intensity.
export type Motion = (number, number, number, number) -> ()
local Art = {}

local function rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

function Art.box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3): Frame
	local block = Instance.new("Frame")
	block.BorderSizePixel = 0
	block.BackgroundColor3 = color
	block.Position = UDim2.fromOffset(x, y)
	block.Size = UDim2.fromOffset(w, h)
	block.Parent = parent
	return block
end

local function shape(parent: Frame, x: number, y: number, scale: number?): Frame
	local part = Art.box(parent, 0, 0, 1, 1, Color3.new())
	part.BackgroundTransparency = 1
	part.Position = UDim2.fromScale(x, y)
	if scale then
		local zoom = Instance.new("UIScale")
		zoom.Scale = scale
		zoom.Parent = part
	end
	return part
end

local function strip(parent: Frame, y: number, h: number, color: string): Frame
	local block = Art.box(parent, 0, 0, 0, h, rgb(color))
	block.Position = UDim2.fromScale(0, y)
	block.Size = UDim2.new(1, 0, 0, h)
	return block
end

local function pixels(parent: Frame, color: string, rectangles: { { number } })
	local c = rgb(color)
	for _, r in rectangles do
		Art.box(parent, r[1], r[2], r[3], r[4], c)
	end
end

local function cloud(
	parent: Frame,
	motion: { Motion },
	x: number,
	y: number,
	scale: number,
	color: string,
	speed: number,
	storm: boolean?
)
	local form = shape(parent, x, y, scale)
	pixels(form, color, {
		{ -60, 0, 122, 22 },
		{ -38, -13, 79, 15 },
		{ -18, -24, 42, 14 },
		{ -82, 12, 158, 12 },
		{ -53, 22, 107, 7 },
	})
	local rim = Art.box(form, -18, -24, 42, 3, rgb(color):Lerp(rgb("#FFF0CE"), 0.32))
	local ledge = Art.box(form, -61, 18, 109, 4, rgb(color):Lerp(rgb("#465773"), 0.16))
	local edgeColor, ledgeColor = rim.BackgroundColor3, ledge.BackgroundColor3
	local lit = rgb("#F1E9FF")
	table.insert(motion, function(t, displacement, height, flash)
		local parallax = -displacement * math.min(speed * 23, 0.42)
		local screenY = displacement + (y - 0.5) * parent.AbsoluteSize.Y + parallax
		form.Visible = math.abs(screenY) <= height / 2 + 34 * scale
		if form.Visible then
			local width = parent.AbsoluteSize.X
			local span = width + 170 * scale
			form.Position = UDim2.new(0, (x * span + t * speed * width) % span - 85 * scale, y, parallax)
			if storm then
				rim.BackgroundColor3 = edgeColor:Lerp(lit, flash)
				ledge.BackgroundColor3 = ledgeColor:Lerp(lit, flash * 0.75)
			end
		end
	end)
end

local function birds(parent: Frame, motion: { Motion }, rng: Random, color: string)
	local flock = shape(parent, 0, 0)
	local poses: { { Frame } } = {}
	for i = 1, 7 do
		local bird = shape(flock, 0, 0)
		local rank = math.ceil((i - 1) / 2)
		bird.Position = UDim2.fromOffset(-rank * 17, (if i % 2 == 0 then -1 else 1) * rank * 9)
		local up, down = shape(bird, 0, 0), shape(bird, 0, 0)
		pixels(up, color, { { -7, -5, 5, 2 }, { -3, -3, 6, 3 }, { 3, -6, 5, 2 } })
		pixels(down, color, { { -7, 1, 6, 2 }, { -3, -1, 6, 3 }, { 3, 1, 5, 2 } })
		poses[i] = { bird, up, down }
	end
	local start = rng:NextNumber(0, 3)
	local duration, y, count = 0, 0, 0
	table.insert(motion, function(t)
		if t >= start + duration then
			if duration > 0 then
				start = t + rng:NextNumber(3, 10)
			end
			duration, y, count = rng:NextNumber(6, 12), rng:NextNumber(0.08, 0.85), rng:NextInteger(3, 7)
			for i, pose in poses do
				pose[1].Visible = i <= count
			end
		end
		flock.Visible = t >= start and duration > 0
		if flock.Visible then
			local phase = (t - start) / duration
			flock.Position = UDim2.new(phase, phase * 82 - 12, y, math.sin(phase * 9) * 10)
			for i = 1, count do
				local up = math.floor(t * 6 + i * 0.3) % 2 == 0
				poses[i][2].Visible, poses[i][3].Visible = up, not up
			end
		end
	end)
end

local function leafFall(parent: Frame, motion: { Motion }, rng: Random)
	for i = 1, 10 do
		local x, phase, rate = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(0.07, 0.13)
		local leaf = Art.box(parent, 0, 0, 6, 3, rgb(if i % 3 == 0 then "#F2C94C" else "#6AD483"))
		table.insert(motion, function(t)
			leaf.Position = UDim2.fromScale(x + 0.035 * math.sin(t * 1.2 + i), (phase + t * rate) % 1)
			leaf.Rotation = math.sin(t * 2 + i) * 55
		end)
	end
end

local function moss(parent: Frame, x: number, y: number)
	pixels(parent, "#2E8B57", { { x, y, 22, 5 }, { x + 2, y + 4, 5, 17 }, { x + 12, y + 4, 4, 26 } })
	pixels(parent, "#6AD483", { { x, y, 19, 3 }, { x + 12, y + 4, 2, 15 } })
end

local function bush(parent: Frame, motion: { Motion }, x: number, y: number, scale: number, shade: string)
	local form = shape(parent, x, y, scale)
	local base = rgb(shade)
	local dark, light = base:Lerp(Color3.new(0, 0, 0), 0.18), base:Lerp(Color3.new(1, 1, 1), 0.32)
	pixels(form, shade, { { -42, -7, 86, 17 }, { -30, -18, 63, 14 }, { -14, -28, 30, 11 } })
	pixels(form, dark:ToHex(), { { -37, -9, 26, 7 }, { 11, -15, 22, 8 } })
	pixels(form, light:ToHex(), { { -9, -26, 17, 4 }, { -28, -17, 12, 3 } })
	pixels(form, base:Lerp(Color3.new(1, 1, 1), 0.14):ToHex(), { { -25, -11, 17, 3 }, { 6, -20, 13, 3 } })
	table.insert(motion, function(t)
		form.Rotation = math.sin(t * 1.3 + x * 9) * 3
	end)
end

local function shimmer(
	parent: Frame,
	motion: { Motion },
	x: number,
	y: number,
	scale: number,
	color: string,
	glint: string?
): Frame
	local water = shape(parent, x, y, scale)
	pixels(water, color, { { -83, 1, 166, 18 }, { -62, -8, 126, 36 }, { -45, -14, 86, 47 } })
	for i = 1, 6 do
		local gleam = Art.box(water, 0, i * 5 - 13, 18 + i % 3 * 7, 2, rgb(glint or "#D6EBD2"))
		table.insert(motion, function(t)
			gleam.Position = UDim2.fromOffset(i * 19 - 70 + math.sin(t * 1.2 + i) * 10, i * 5 - 13)
			gleam.BackgroundTransparency = 0.51 + math.sin(t * 2.4 + i) * 0.32
		end)
	end
	return water
end

-- Lily pads with pink blossoms that bob on the pond surface.
local function lilies(motion: { Motion }, water: Frame)
	for i, spot in { { -58, 4 }, { 34, -4 }, { 60, 12 }, { -20, 14 } } do
		local pad = Art.box(water, spot[1], spot[2], 14, 5, rgb("#3FA45E"))
		Art.box(pad, 9, 0, 5, 2, rgb("#68C7E8"))
		if i % 2 == 1 then
			Art.box(pad, 3, -4, 6, 4, rgb("#F59AC0"))
			Art.box(pad, 5, -6, 2, 2, rgb("#FFD6E8"))
		end
		table.insert(motion, function(t)
			pad.Position = UDim2.fromOffset(spot[1], spot[2] + math.round(math.sin(t * 1.3 + i)))
		end)
	end
end

-- Cattails and reeds that sway at the pond's edges.
local function reeds(parent: Frame, motion: { Motion }, x: number, y: number, count: number)
	for i = 1, count do
		local stem = shape(parent, x, y)
		local height = 26 + i % 3 * 9
		pixels(stem, "#2E8B57", { { i * 7, -height, 3, height } })
		pixels(stem, "#7A4A28", { { i * 7 - 1, -height - 1, 5, 9 } })
		pixels(stem, "#6AD483", { { i * 7 + 3, -height + 12, 5, 2 } })
		table.insert(motion, function(t)
			stem.Rotation = math.sin(t * 1.4 + i * 0.7 + x * 5) * 4
		end)
	end
end

-- Mossy cut stump with growth rings.
local function stump(parent: Frame, x: number, y: number, scale: number)
	local form = shape(parent, x, y, scale)
	pixels(form, "#6E3F24", { { -22, -26, 44, 30 }, { -28, 0, 56, 8 } })
	pixels(form, "#4D2A17", { { -22, -26, 6, 30 }, { 12, -20, 4, 22 } })
	pixels(form, "#E8C99A", { { -20, -32, 40, 8 } })
	pixels(form, "#C99A62", { { -14, -31, 28, 6 } })
	pixels(form, "#E8C99A", { { -9, -30, 18, 4 } })
	pixels(form, "#B07A44", { { -3, -29, 6, 2 } })
	pixels(form, "#4EC46E", { { -24, -8, 14, 5 }, { 10, -4, 16, 4 } })
end

-- A few butterflies drifting over the clearing.
local function butterflies(parent: Frame, motion: { Motion }, rng: Random)
	for i = 1, 3 do
		local wingColor = ({ "#FFB84D", "#F59AC0", "#8FD3FF" })[i]
		local fly = shape(parent, 0, 0)
		local left = Art.box(fly, -6, -3, 5, 5, rgb(wingColor))
		local right = Art.box(fly, 2, -3, 5, 5, rgb(wingColor))
		Art.box(fly, -1, -3, 2, 6, rgb("#4D2A17"))
		local x, y, speed = rng:NextNumber(0.1, 0.9), rng:NextNumber(0.05, 0.2), rng:NextNumber(0.03, 0.06)
		table.insert(motion, function(t)
			fly.Position = UDim2.fromScale(
				(x + math.sin(t * speed * 9 + i) * 0.08 + t * speed * 0.2) % 1,
				y + math.sin(t * 1.7 + i * 2) * 0.03
			)
			local flap = math.abs(math.sin(t * 9 + i))
			left.Size = UDim2.fromOffset(math.max(1, math.round(5 * flap)), 5)
			left.Position = UDim2.fromOffset(-1 - left.Size.X.Offset, -3)
			right.Size = left.Size
		end)
	end
end

local function ferns(parent: Frame, motion: { Motion }, rng: Random)
	strip(parent, 0.15, 40, "#4EC46E")
	strip(parent, 0.23, 1400, "#2F8A4C")
	strip(parent, 0.25, 8, "#38A85A")
	for i = 0, 10 do
		local x = i / 10
		local scale = rng:NextNumber(0.8, 1.5)
		if math.abs(x - 0.5) < 0.17 then
			continue -- keep the pond clearing open
		end
		local trunk = shape(parent, x, 0.18, scale)
		pixels(
			trunk,
			"#6E3F24",
			{ { -24, -260, 48, 268 }, { -28, -5, 58, 10 }, { -40, 4, 29, 9 }, { 12, 8, 30, 9 } }
		)
		moss(trunk, -22, -29)
		pixels(trunk, "#4D2A17", { { 5, -144, 5, 77 }, { 12, -62, 4, 58 }, { -19, -108, 3, 86 } })
		pixels(trunk, "#8B5332", { { -12, -260, 9, 267 }, { -28, 5, 13, 4 } })
	end
	local path = shape(parent, 0.5, 0.36)
	pixels(path, "#C9A574", {
		{ -20, 6, 40, 10 },
		{ -34, 16, 52, 10 },
		{ -52, 26, 64, 12 },
		{ -72, 38, 80, 22 },
	})
	local water = shimmer(parent, motion, 0.5, 0.3, 1.55, "#68C7E8", "#C8F4FF")
	pixels(water, "#3E9FC4", { { -83, 17, 166, 3 } })
	lilies(motion, water)
	reeds(parent, motion, 0.36, 0.31, 4)
	reeds(parent, motion, 0.61, 0.3, 3)
	stump(parent, 0.86, 0.3, 1.2)
	local rock = shape(parent, 0.13, 0.31, 1.3)
	pixels(rock, "#8A9A8E", { { -18, -12, 36, 14 }, { -12, -18, 24, 6 } })
	pixels(rock, "#B6C4B8", { { -10, -17, 14, 3 } })
	pixels(rock, "#4EC46E", { { -18, -13, 16, 4 } })
	for i = 1, 42 do
		local patch = shape(parent, rng:NextNumber(), rng:NextNumber(0.24, 0.83), rng:NextNumber(0.65, 1.45))
		if i % 4 == 0 then
			pixels(patch, "#F3E2C0", { { -2, 0, 4, 9 } })
			pixels(
				patch,
				if i % 8 == 0 then "#F06A8E" else "#E0413A",
				{ { -8, -5, 16, 5 }, { -4, -8, 8, 3 } }
			)
			pixels(patch, "#FFF4E0", { { -4, -6, 3, 2 }, { 3, -4, 2, 2 } })
		else
			pixels(patch, "#2E8B57", { { -1, 0, 2, 11 }, { 1, 5, 5, 2 } })
			pixels(patch, if i % 2 == 0 then "#F59AC0" else "#FFE36E", { { -4, -2, 8, 4 }, { -2, -4, 4, 8 } })
		end
	end
	for i = 1, 8 do
		bush(parent, motion, i / 8 - 0.06, 0.22 + i % 3 * 0.026, 0.65 + i % 4 * 0.2, "#3FA45E")
	end
	butterflies(parent, motion, rng)
end

local function timber(parent: Frame, motion: { Motion }, rng: Random)
	for i = 0, 12 do
		local x = i / 12 + rng:NextNumber(-0.02, 0.02)
		local scale = rng:NextNumber(0.65, 1.5)
		if math.abs(x - 0.5) < 0.16 then
			continue -- the clearing over the pond stays open to the sky
		end
		local tree = shape(parent, x, 0.7, scale)
		pixels(
			tree,
			if i % 2 == 0 then "#6E3F24" else "#8B5332",
			{ { -22, -385, 46, 554 }, { -28, 148, 56, 23 }, { -40, 165, 83, 12 } }
		)
		pixels(tree, "#A9683F", { { -8, -388, 5, 555 }, { 7, -108, 3, 180 } })
		pixels(tree, "#4D2A17", { { -16, -168, 5, 112 }, { 14, -291, 3, 150 }, { 2, 49, 4, 87 } })
		for branch = 1, 3 do
			local fork = Art.box(tree, -53 + branch % 2 * 48, branch * 70 - 220, 85, 9, rgb("#6E3F24"))
			fork.Rotation = if branch % 2 == 0 then -23 else 25
			moss(fork, if branch % 2 == 0 then 54 else 4, 1)
			local rotation = fork.Rotation
			table.insert(motion, function(t)
				fork.Rotation = rotation + math.sin(t * 1.1 + i + branch) * 4
			end)
		end
	end
	for i = 1, 5 do
		local beam = Art.box(parent, 0, 0, 18 + i * 9, 460, rgb("#FFF6C2"))
		beam.Position = UDim2.new(i * 0.21 - 0.08, 0, 0, -55)
		beam.Rotation = -28
		table.insert(motion, function(t)
			beam.BackgroundTransparency = 0.78 + math.sin(t * 1.1 + i) * 0.07
		end)
	end
	for i = 1, 23 do
		local mote = Art.box(parent, 0, 0, i % 2 + 2, i % 2 + 2, rgb("#FFF6C2"))
		local x, y = rng:NextNumber(), rng:NextNumber()
		table.insert(motion, function(t)
			mote.Position = UDim2.fromScale(x + math.sin(t + i) * 0.018, (y - t * 0.023) % 1)
			mote.BackgroundTransparency = 0.45 + math.sin(t * 1.4 + i) * 0.36
		end)
	end
	birds(parent, motion, rng, "#2E5E3E")
end

local function leaves(parent: Frame, motion: { Motion }, rng: Random)
	for level = 1, 5 do
		for i = 0, 13 do
			local x = i / 12 + rng:NextNumber(-0.05, 0.05)
			local y = 0.36 + level * 0.114 + rng:NextNumber(-0.06, 0.08)
			if level > 2 or math.abs(x - 0.48) > 0.23 then
				bush(
					parent,
					motion,
					x,
					y,
					rng:NextNumber(0.95, 2.2),
					({ "#6AD483", "#52C077", "#45B36B", "#2E8B57", "#277A4B" })[level]
				)
			end
		end
	end
	cloud(parent, motion, 0.55, 0.15, 1.12, "#F2FBF3", 0.009)
	birds(parent, motion, rng, "#3E5047")
end

local function ridge(parent: Frame, x: number, y: number, scale: number, color: string, snow: string?)
	local peak = shape(parent, x, y, scale)
	pixels(peak, color, {
		{ -125, 0, 270, 128 },
		{ -95, -27, 203, 38 },
		{ -66, -52, 156, 27 },
		{ -43, -75, 105, 24 },
		{ -22, -97, 61, 23 },
		{ -9, -111, 29, 15 },
	})
	if snow then
		pixels(peak, color, { { -94, -48, 41, 23 }, { -84, -64, 23, 17 }, { -78, -76, 11, 12 } })
		pixels(peak, snow, { { -78, -76, 11, 12 }, { -84, -64, 22, 7 }, { -76, -57, 8, 6 } })
		pixels(peak, snow, {
			{ -9, -111, 29, 14 },
			{ -22, -97, 61, 18 },
			{ -43, -79, 91, 10 },
			{ -31, -69, 24, 12 },
			{ 17, -69, 30, 17 },
			{ 32, -52, 25, 12 },
		})
		pixels(
			peak,
			"#C3D9E3",
			{ { 16, -111, 7, 14 }, { 24, -96, 15, 17 }, { 31, -79, 19, 10 }, { 36, -69, 14, 16 } }
		)
	end
end

local function cottageAt(parent: Frame, motion: { Motion }, x: number, y: number, scale: number)
	local cottage = shape(parent, x, y, scale)
	pixels(cottage, "#865E51", { { 10, -32, 7, 19 }, { 9, -34, 9, 3 } })
	for i = 1, 2 do
		local puff = Art.box(cottage, 0, 0, 7 + i, 4 + i, rgb("#E9E2C9"))
		table.insert(motion, function(t)
			local f = (t * 0.28 + i / 2 + x) % 1
			puff.Position = UDim2.fromOffset(10 + f * 17 + math.sin(f * 6) * 3, -37 - f * 23)
			puff.BackgroundTransparency = 0.32 + f * 0.68
		end)
	end
	pixels(cottage, "#F2CA92", { { -20, -9, 42, 23 } })
	pixels(
		cottage,
		"#A4564D",
		{ { -26, -14, 53, 6 }, { -19, -20, 39, 6 }, { -12, -26, 26, 6 }, { -4, -31, 10, 5 } }
	)
	pixels(cottage, "#49584E", { { -14, -2, 8, 8 }, { 8, -3, 8, 17 } })
end

local function vale(parent: Frame, motion: { Motion }, rng: Random)
	for i = 0, 7 do
		ridge(parent, i / 7, 0.69 + (i % 2) * 0.03, 1.45, if i % 2 == 0 then "#738F79" else "#648474", nil)
	end
	strip(parent, 0.67, 260, "#8E9B62")
	for row = 0, 5 do
		for column = -1, 6 do
			local patch = Art.box(
				parent,
				0,
				0,
				0,
				43,
				rgb(({ "#A9AD6D", "#BBA56B", "#7F915B", "#C7B47C", "#6C8A63" })[rng:NextInteger(1, 5)])
			)
			patch.Size = UDim2.new(0.164, -3, 0, 48)
			patch.Position = UDim2.new(column * 0.164 + row % 2 * 0.075, 0, 0.61, row * 50)
		end
	end
	for i = 0, 13 do
		shimmer(
			parent,
			motion,
			0.19 + i * 0.043 + math.sin(i * 0.82) * 0.09,
			0.65 + i * 0.026,
			0.36 + i * 0.025,
			"#6C9D9E"
		)
	end
	for i = 1, 15 do
		cottageAt(parent, motion, (i * 0.127) % 1, 0.7 + (i % 3) * 0.063, rng:NextNumber(0.55, 1.0))
	end
	for i = 1, 5 do
		local x, y = (i - 0.5) / 5, 0.79 + i % 2 * 0.056
		local farmer = shape(parent, x, y)
		pixels(farmer, "#E6BD83", { { -3, -13, 6, 6 }, { -6, -15, 12, 2 } })
		pixels(farmer, "#65788A", { { -3, -7, 7, 7 } })
		local boot = Art.box(farmer, -3, 0, 3, 5, rgb("#433C39"))
		Art.box(farmer, 2, 0, 3, 5, rgb("#433C39"))
		local hoe = Art.box(farmer, 5, -8, 2, 12, rgb("#775538"))
		Art.box(hoe, 0, 10, 6, 3, rgb("#45545A"))
		table.insert(motion, function(t)
			local cycle = (t + i * 3) % 12
			local walk = cycle < 4 or (cycle >= 6 and cycle < 10)
			local stride = math.clamp(cycle, 0, 4) - math.clamp(cycle - 6, 0, 4)
			farmer.Position = UDim2.new(x, stride * 5, y, 0)
			boot.Rotation = if walk then math.sin(t * 8) * 28 else 0
			hoe.Rotation = if walk then -22 else -38 + math.sin(t * 4) * 44
		end)
	end
	for _, x in { 0.32, 0.73 } do
		local mill = shape(parent, x, 0.68)
		pixels(mill, "#C89F75", { { -12, -36, 24, 38 }, { -9, -45, 18, 12 } })
		pixels(mill, "#77544B", { { -14, -40, 28, 6 }, { -8, -48, 16, 8 }, { -3, -10, 7, 12 } })
		local hub = Art.box(mill, -2, -37, 4, 4, rgb("#624D40"))
		for i = 1, 4 do
			local arm = shape(hub, 0.5, 0.5)
			arm.Rotation = i * 90
			pixels(arm, "#775C46", { { -1, -33, 3, 33 } })
			pixels(arm, "#EBD9AA", { { 2, -32, 7, 21 } })
		end
		table.insert(motion, function(t)
			hub.Rotation = t * 27 + x * 90
		end)
	end
	for i = 1, 5 do
		cloud(parent, motion, i / 5, 0.08 + i % 3 * 0.1, 0.56 + i % 2 * 0.28, "#D8E2DA", 0.008)
	end
	strip(parent, 0.885, 11, "#494A46")
	strip(parent, 0.883, 3, "#D3BA89")
	strip(parent, 0.899, 3, "#C3AA7D")
	for i = 0, 47 do
		local tie = Art.box(parent, 0, 0, 4, 14, rgb("#7A654C"))
		tie.Position = UDim2.fromScale(i / 47, 0.882)
	end
	local train = shape(parent, 0, 0.883)
	pixels(train, "#AB534D", { { -7, -24, 42, 24 }, { -1, -34, 20, 12 }, { -17, -10, 12, 10 } })
	pixels(train, "#D49761", { { 40, -20, 43, 20 }, { 88, -20, 46, 20 } })
	pixels(
		train,
		"#F5D9A0",
		{ { 4, -29, 8, 8 }, { 47, -16, 9, 7 }, { 64, -16, 9, 7 }, { 94, -16, 9, 7 }, { 112, -16, 9, 7 } }
	)
	pixels(train, "#393832", {
		{ -4, -5, 9, 10 },
		{ 20, -5, 9, 10 },
		{ 44, -5, 9, 10 },
		{ 69, -5, 9, 10 },
		{ 92, -5, 9, 10 },
		{ 121, -5, 9, 10 },
	})
	table.insert(motion, function(t)
		train.Position = UDim2.fromScale(1.12 - (t * 0.087 % 1.75), 0.883)
	end)
	for _, x in { 0.12, 0.24, 0.8, 0.91 } do
		local tower = shape(parent, x, 0.742, rng:NextNumber(0.65, 0.88))
		pixels(tower, "#E4D9BE", { { -3, -66, 6, 66 }, { -5, -11, 10, 11 } })
		local blades = Art.box(tower, -1, -67, 2, 2, rgb("#FFF0D7"))
		for j = 1, 3 do
			local blade = Art.box(blades, 0, 0, 2, 2, rgb("#FFF0D7"))
			blade.Rotation = j * 120
			Art.box(blade, -2, -31, 5, 31, rgb("#EDE8D5"))
		end
		table.insert(motion, function(t)
			blades.Rotation = t * 42 + x * 180
		end)
	end
	for i = 1, 5 do
		local x, y = i / 6, 0.23 + i % 3 * 0.091
		local balloon = shape(parent, x, y, rng:NextNumber(0.45, 0.9))
		pixels(
			balloon,
			({ "#B76F70", "#DFC07E", "#A596B5", "#B76F70", "#C6AA69" })[i],
			{ { -14, -22, 28, 23 }, { -10, -27, 20, 6 }, { -9, 1, 18, 5 } }
		)
		pixels(balloon, "#ECD3AB", { { -4, -25, 7, 29 }, { -5, 6, 2, 6 }, { 4, 6, 2, 6 } })
		pixels(balloon, "#835B4B", { { -6, 11, 13, 6 } })
		table.insert(motion, function(t)
			balloon.Position = UDim2.new(x + math.sin(t * 0.21 + i) * 0.018, 0, y, math.sin(t * 1.4 + i) * 10)
		end)
	end
	birds(parent, motion, rng, "#4D5754")
end

local function skies(parent: Frame, motion: { Motion }, index: number, rng: Random)
	local colors = if index == 5
		then { "#D2DEE1", "#F5ECDC", "#FCF6E9" }
		elseif index == 6 then { "#8DA4BC", "#ADBFD0", "#E1E7E9" }
		else { "#43485F", "#505973", "#65748D" }
	if index == 7 then
		for _ = 1, 14 do
			local x, y = rng:NextNumber(-0.08, 1.08), rng:NextNumber(0.29, 0.92)
			ridge(parent, x, y, rng:NextNumber(0.8, 2.6), "#414A64", "#79889C")
		end
	end
	for depth = 1, 3 do
		if index == 6 and depth == 3 then
			-- Only the low foreground cloud sea draws over these snowcaps.
			for row = 1, 3 do
				for i = 0, 3 do
					ridge(
						parent,
						(i + row % 2 * 0.45) / 3,
						0.19 + (row - 1) * 0.33 + i % 2 * 0.05,
						1.05 + (i + row) % 3 * 0.23,
						if row % 2 == 0 then "#536781" else "#617892",
						"#FCF4E7"
					)
				end
			end
		end
		for i = 1, 8 do
			local y = rng:NextNumber(0.05, 0.94)
			if index == 6 and depth == 3 then
				y = 0.95 + i % 2 * 0.03
			end
			cloud(
				parent,
				motion,
				(i / 8 + depth * 0.04) % 1,
				y,
				rng:NextNumber(0.8, 2.6) + depth * 0.22,
				colors[depth],
				(0.004 + depth * 0.003) * (if index == 7 then 2.2 else 1),
				index == 7
			)
		end
	end
	if index == 5 then
		birds(parent, motion, rng, "#506F7B")
	end
end

function Art.populate(parent: Frame, index: number): { Motion }
	local motion = {}
	local rng = Random.new(73 + index * 41)
	if index == 1 then
		ferns(parent, motion, rng)
		birds(parent, motion, rng, "#2E5E3E")
	elseif index == 2 then
		timber(parent, motion, rng)
	elseif index == 3 then
		leaves(parent, motion, rng)
	elseif index == 4 then
		vale(parent, motion, rng)
	else
		skies(parent, motion, index, rng)
	end
	if index <= 3 then
		leafFall(parent, motion, rng)
	end
	return motion
end

return Art
