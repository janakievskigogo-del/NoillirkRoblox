--!strict

local Art = require(script.Parent.Art)
local Space = {}

local function block(parent: Frame, x: number, y: number, w: number, h: number, color: string): Frame
	return Art.box(parent, x, y, w, h, Color3.fromHex(color))
end

-- Pixel silhouettes use horizontal chords, keeping the planets crisp at every viewport width.
local function disc(parent: Frame, x: number, y: number, radius: number, color: string)
	local row = math.max(2, math.floor(radius / 6))
	for dy = -radius, radius - 1, row do
		local h = math.min(row, radius - dy)
		local dx = math.round(math.sqrt(radius ^ 2 - (dy + h / 2) ^ 2))
		block(parent, x - dx, y + dy, dx * 2, h, color)
	end
end

local function body(
	parent: Frame,
	motion: { Art.Motion },
	name: string,
	x: number,
	y: number,
	depth: number,
	speed: number
): Frame
	local root = block(parent, 0, 0, 1, 1, "#16192E")
	root.Name = name
	root.BackgroundTransparency = 1
	root.Position = UDim2.fromScale(x, y)
	table.insert(motion, function(t, offset, height)
		local dy = -offset * depth + math.sin(t * 0.4 + x * 9) * 4
		root.Visible = math.abs(offset + (y - 0.5) * parent.AbsoluteSize.Y + dy) < height / 2 + 150
		if root.Visible then
			local width = parent.AbsoluteSize.X
			local px = if speed == 0 then x * width else ((width + 160) * x + t * speed) % (width + 160) - 80
			root.Position = UDim2.new(0, px, y, dy)
		end
	end)
	return root
end

local function orbit(parent: Frame, motion: { Art.Motion })
	for i = 0, 31 do
		local x = (i + 0.5) / 32
		local y = 0.84 + (x - 0.5) ^ 2 * 0.38
		for j, color in { "#649DBC", "#ACE5DA", "#487C9C", "#345777" } do
			local heights = { 7, 3, 9, 22 }
			local offsets = { -10, -3, 0, 9 }
			local rim = block(parent, 0, 0, 1, 1, color)
			rim.Position = UDim2.new(i / 32, 0, y, offsets[j])
			rim.Size = UDim2.new(1 / 32, 1, 0, heights[j])
			rim.BackgroundTransparency = if j == 1 then 0.64 else 0.14
		end
	end
	for j = 1, 2 do
		for i = 0, 23 do
			local x = i / 24
			local wave = math.sin(x * 7 + j)
			local ribbon = block(parent, 0, 0, 1, 1, if j == 1 then "#66D8B8" else "#B299DE")
			ribbon.Size = UDim2.new(1 / 24, 1, 0, 12 + wave * 8)
			table.insert(motion, function(t)
				ribbon.Position =
					UDim2.fromScale(x, 0.36 + j * 0.09 + wave * 0.05 + math.sin(t * 0.45 + x * 8) * 0.013)
				ribbon.BackgroundTransparency = 0.66 + math.sin(t * 0.6 + i * 0.4) * 0.1
			end)
		end
	end
	for i = 1, 3 do
		local sat = body(parent, motion, "Satellite", i * 0.29, i * 0.24, 0.13, 9 + i)
		block(sat, -23, -1, 46, 3, "#B9C7D2")
		for _, x in { -24, -17, 11, 18 } do
			block(sat, x, -6, 6, 12, "#6898D2")
		end
		block(sat, -5, -7, 11, 14, "#D9C697")
		block(sat, 1, -14, 2, 7, "#EEE3C9")
	end
end

local function lunar(parent: Frame, motion: { Art.Motion }, rng: Random)
	local moon = body(parent, motion, "Moon", 0.31, 0.47, 0.34, 0)
	disc(moon, 0, 0, 83, "#9A9EB7")
	disc(moon, -5, -4, 76, "#D7D7DD")
	for _, pit in
		{ { -29, -28, 17 }, { 20, -40, 9 }, { 24, 12, 20 }, { -40, 24, 10 }, { -12, 49, 7 }, { 3, -12, 5 } }
	do
		disc(moon, pit[1], pit[2], pit[3], "#B2B4C7")
		block(moon, pit[1] - pit[3] / 2, pit[2] - pit[3] + 2, pit[3], 3, "#989BB2")
	end
	for i = 1, 13 do
		local rock = body(parent, motion, "Asteroid", rng:NextNumber(), i / 15, 0.12, 3 + i % 4)
		local size = rng:NextInteger(5, 13)
		block(rock, -size, -4, size * 2, size, "#81778D")
		block(rock, -size + 3, -8, size, 5, "#AB99A4")
		block(rock, 1, 0, size, size - 2, "#625B76")
		rock.Rotation = i * 39
	end
	for i = 1, 70 do
		local dust = block(parent, 0, 0, 2 + i % 3, 2, "#EACABA")
		dust.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber())
		dust.BackgroundTransparency = rng:NextNumber(0.35, 0.75)
	end
end

local function deep(parent: Frame, motion: { Art.Motion }, rng: Random)
	for i = 1, 6 do
		local cloud = body(parent, motion, "Nebula", (i * 0.39) % 1, i / 7, 0.26, 0)
		for _ = 1, 18 do
			local x = rng:NextInteger(-100, 100)
			local haze = block(
				cloud,
				x,
				x * 0.25 + rng:NextInteger(-18, 18),
				rng:NextInteger(26, 78),
				rng:NextInteger(8, 23),
				if i % 2 == 0 then "#8574AD" else "#5A9EA7"
			)
			haze.BackgroundTransparency = 0.87
		end
	end
	for i = 1, 110 do
		local star = block(parent, 0, 0, 1 + i % 3, 2, "#E3DDEF")
		star.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber())
		star.BackgroundTransparency = rng:NextNumber(0.18, 0.65)
	end
	for i, color in { "#80BDCB", "#DA9A83", "#B8A2D5" } do
		local planet = body(parent, motion, "Planet", if i == 2 then 0.72 else 0.27, i * 0.29 - 0.1, 0.18, 0)
		local radius = if i == 2 then 40 else 13 + i
		disc(planet, 0, 0, radius, color)
		block(planet, -radius + 3, -5, 2 * radius - 6, 5, "#C4B9BA")
		if i == 2 then
			block(planet, -37, 9, 73, 6, "#BA7B76")
			for j = -12, 12 do
				local arc = math.sqrt(1 - (j / 12) ^ 2) * 10
				block(planet, j * 5, -j + arc, 6, 4, "#EBD0A4")
				if math.abs(j) > 7 then
					block(planet, j * 5, -j - arc, 6, 3, "#B6A0A3")
				end
			end
		end
	end
	for i = 1, 3 do
		local comet = body(parent, motion, "Comet", i / 4, i * 0.33 - 0.16, 0.11, 36 + i * 8)
		for j = 1, 6 do
			block(comet, -j * 5, -j * 2, 7, 3, "#94CDE0").BackgroundTransparency = j / 8
		end
		block(comet, -2, -2, 6, 5, "#FFF0D2")
	end
end

function Space.populate(parent: Frame, name: string): { Art.Motion }
	local motion: { Art.Motion } = {}
	local rng = Random.new(8642)
	if name == "Stratoveil" then
		orbit(parent, motion)
	elseif name == "Lunar Reach" then
		lunar(parent, motion, rng)
	elseif name == "Deep Field" then
		deep(parent, motion, rng)
	end
	return motion
end

return Space
