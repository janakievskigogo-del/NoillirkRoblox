--!strict

-- Time, band center relative to viewport center, viewport height, lightning intensity.
export type Motion = (number, number, number, number) -> ()
local Bands = require(script.Parent.Bands)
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

-- Continuous mountain walls frame both screen edges from the Vale horizon up to the summits near 12,000 m.
-- Geometry is a pure function of absolute track pixels, so every band draws its own slice and the
-- slices meet without seams.
local WALL_BASE = Bands.altitudeToPixels(470)
local WALL_TOP = Bands.altitudeToPixels(12000)
local WALL_ROW = 16
local WALL_KEYS: { { number | string } } = {
	{ Bands.altitudeToPixels(470), "#6E9A66", "#8DBB78" },
	{ Bands.altitudeToPixels(1500), "#4F7D5A", "#6FA06A" },
	{ Bands.altitudeToPixels(5000), "#3E6450", "#5C8664" },
	{ Bands.altitudeToPixels(6200), "#667792", "#93A4BC" },
	{ Bands.altitudeToPixels(9000), "#4C5470", "#7A86A2" },
	{ WALL_TOP, "#3E4560", "#6B7590" },
}
local SNOW_FROM = Bands.altitudeToPixels(5600)
local PINES_TO = Bands.altitudeToPixels(6000)

local function wallWidth(p: number, side: number, far: boolean): number
	local u = (p - WALL_BASE) / (WALL_TOP - WALL_BASE)
	local rise = math.min(1, u * 5)
	local taper = math.clamp((1 - u) * 3.2, 0, 1) ^ 0.8
	-- Summits: sharp jagged teeth once the walls narrow.
	local teeth = if taper < 1 then math.abs(math.sin(p * 0.05 + side * 1.3)) * 0.05 * (1 - taper) else 0
	local noise = math.sin(p * 0.011 + side * 2.1) * 0.03 + math.sin(p * 0.037 + side) * 0.014
	return math.max(0, ((0.05 + 0.19 * rise) + noise + (if far then 0.08 else 0)) * taper - teeth)
end

local function wallColors(p: number): (Color3, Color3)
	for i = 2, #WALL_KEYS do
		local a, b = WALL_KEYS[i - 1], WALL_KEYS[i]
		if p <= (b[1] :: number) or i == #WALL_KEYS then
			local f = math.clamp((p - (a[1] :: number)) / ((b[1] :: number) - (a[1] :: number)), 0, 1)
			return rgb(a[2] :: string):Lerp(rgb(b[2] :: string), f),
				rgb(a[3] :: string):Lerp(rgb(b[3] :: string), f)
		end
	end
	return rgb("#3E4560"), rgb("#6B7590")
end

local function pine(parent: Frame, x: UDim, y: number, scale: number, color: Color3)
	local tree = Art.box(parent, 0, 0, 1, 1, Color3.new())
	tree.BackgroundTransparency = 1
	tree.Position = UDim2.new(x, UDim.new(y, 0))
	local zoom = Instance.new("UIScale")
	zoom.Scale = scale
	zoom.Parent = tree
	local light = color:Lerp(Color3.new(1, 1, 1), 0.15)
	for i, row in { { -3, -26, 6, 6 }, { -6, -20, 12, 6 }, { -9, -14, 18, 6 }, { -12, -8, 24, 7 } } do
		Art.box(tree, row[1], row[2], row[3], row[4], if i % 2 == 0 then color else light)
	end
	Art.box(tree, -2, -1, 4, 5, rgb("#4D2A17"))
end

local function walls(parent: Frame, motion: { Motion }, finish: number, height: number)
	local bandStart = finish - height
	local from = math.max(WALL_BASE - 30, bandStart)
	local to = math.min(WALL_TOP, finish)
	if from >= to then
		return
	end
	local first = math.floor(from / WALL_ROW) * WALL_ROW
	local sky = rgb("#C9DDE8")
	local snowWhite, snowShade = rgb("#F4F8FC"), rgb("#C9D8EA")
	-- Pines are planted after every slab so higher rows never paint over them.
	local forest: { { any } } = {}
	local row = 0
	for p = first, to, WALL_ROW do
		row += 1
		local y = (finish - p - WALL_ROW) / height
		local body, rim = wallColors(p)
		for _, side in { -1, 1 } do
			for _, far in { true, false } do
				local w = wallWidth(p, side, far)
				if w > 0.002 then
					local jag = math.round(math.sin(p * 0.21 + side) * 5)
					local color = if far then body:Lerp(sky, 0.45) else body
					local slab = Art.box(parent, 0, 0, 0, WALL_ROW + 1, color)
					slab.Size = UDim2.new(w, jag, 0, WALL_ROW + 1)
					slab.Position = if side < 0 then UDim2.fromScale(0, y) else UDim2.new(1 - w, -jag, y, 0)
					if p > SNOW_FROM then
						-- Snowfields hug the inner faces and spread wider toward the summits.
						local depth = math.clamp((p - SNOW_FROM) / (WALL_TOP - SNOW_FROM) * 1.3 + 0.12, 0, 1)
						local cover =
							math.clamp(depth * (0.55 + 0.45 * math.sin(p * 0.045 + side * 2)), 0.08, 1)
						local snow =
							Art.box(slab, 0, 0, 0, WALL_ROW + 1, if far then snowShade else snowWhite)
						snow.Size = UDim2.fromScale(cover, 1)
						snow.Position = if side < 0 then UDim2.fromScale(1 - cover, 0) else UDim2.new()
						if not far then
							local shadow = Art.box(slab, 0, 0, 4, WALL_ROW + 1, snowShade)
							shadow.Position = if side < 0
								then UDim2.new(1 - cover, -4, 0, 0)
								else UDim2.fromScale(cover, 0)
						end
					end
					if not far then
						-- Lit inner rim and darker strata every few rows.
						local edge =
							Art.box(slab, 0, 0, 6, WALL_ROW + 1, if p > SNOW_FROM then snowWhite else rim)
						edge.Position = if side < 0 then UDim2.new(1, -6, 0, 0) else UDim2.fromOffset(0, 0)
						if row % 4 == 0 and p <= SNOW_FROM then
							local stratum = Art.box(slab, 0, 6, 0, 3, body:Lerp(Color3.new(0, 0, 0), 0.18))
							stratum.Size = UDim2.new(1, -10, 0, 3)
							stratum.Position = UDim2.fromOffset(if side < 0 then 0 else 10, 6)
						end
						if p < PINES_TO and row % 2 == 0 then
							for k = 0, 2 do
								local inset = k * 0.05 + (row % 3) * 0.012
								if inset < w - 0.02 then
									local x = if side < 0
										then UDim.new(w - inset, jag - 8)
										else UDim.new(1 - w + inset, -jag + 8)
									table.insert(forest, {
										x,
										y,
										0.8 + ((row + k) % 3) * 0.25,
										rgb(if (row + k) % 2 == 0 then "#2E5E3E" else "#3A7048"),
									})
								end
							end
						end
					end
				end
			end
		end
	end
	for _, tree in forest do
		pine(parent, tree[1], tree[2], tree[3], tree[4])
	end
	-- Waterfall pouring down the left wall through the foothills.
	local fallTop, fallBottom = Bands.altitudeToPixels(3400), Bands.altitudeToPixels(1300)
	if fallTop > bandStart and fallBottom < finish then
		local top = math.min(fallTop, finish)
		local bottom = math.max(fallBottom, bandStart)
		local column = Art.box(parent, 0, 0, 14, 0, rgb("#BFE8FF"))
		column.Position = UDim2.fromScale(0.05, (finish - top) / height)
		column.Size = UDim2.new(0, 14, (top - bottom) / height, 0)
		column.BackgroundTransparency = 0.1
		for i = 1, 6 do
			local streak = Art.box(column, 2 + i % 3 * 3, 0, 3, 18, rgb("#FFFFFF"))
			table.insert(motion, function(t)
				streak.Position = UDim2.new(0, 2 + i % 3 * 3, (t * 0.35 + i / 6) % 1, 0)
			end)
		end
		if fallBottom >= bandStart then
			for i = 1, 4 do
				local mist = Art.box(parent, 0, 0, 16, 8, rgb("#FFFFFF"))
				table.insert(motion, function(t)
					local f = (t * 0.5 + i / 4) % 1
					mist.Position =
						UDim2.new(0.05, -8 + (i - 2.5) * 10 * f, (finish - fallBottom) / height, -f * 16)
					mist.BackgroundTransparency = 0.3 + f * 0.7
				end)
			end
		end
	end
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
		-- Exposed roots spreading from the trunk base.
		pixels(
			trunk,
			"#5A3320",
			{ { -58, 8, 22, 6 }, { -50, 13, 12, 5 }, { 28, 10, 26, 6 }, { 44, 15, 12, 5 } }
		)
		pixels(trunk, "#8B5332", { { -56, 8, 14, 2 }, { 30, 10, 16, 2 } })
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
	for i = 1, 64 do
		local patch = shape(parent, rng:NextNumber(), rng:NextNumber(0.24, 1.15), rng:NextNumber(0.65, 1.45))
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
	-- Ground texture: darker grass flecks across the lower meadow.
	for _ = 1, 40 do
		local fleck = Art.box(parent, 0, 0, 8 + rng:NextInteger(0, 8), 3, rgb("#2A7D45"))
		fleck.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber(0.36, 1.2))
	end
	-- Swaying grass tufts.
	for i = 1, 36 do
		local tuft = shape(parent, rng:NextNumber(), rng:NextNumber(0.34, 1.2), rng:NextNumber(0.8, 1.4))
		local shade = if i % 3 == 0 then "#6AD483" elseif i % 3 == 1 then "#4EC46E" else "#38A85A"
		pixels(tuft, shade, { { -5, -10, 2, 10 }, { -1, -14, 2, 14 }, { 3, -9, 2, 9 } })
		local phase = rng:NextNumber(0, 6)
		table.insert(motion, function(t)
			tuft.Rotation = math.sin(t * 1.6 + phase) * 7
		end)
	end
	-- Fern fronds framing the lower corners.
	for i = 1, 8 do
		local x = if i <= 4 then 0.02 + i * 0.06 else 0.98 - (i - 4) * 0.06
		local frond = shape(parent, x, 0.5 + (i % 4) * 0.16, 1.2 + (i % 3) * 0.3)
		local lean = if i <= 4 then 1 else -1
		for leaf = 0, 6 do
			local length = 16 - leaf * 2
			local shade = if leaf % 2 == 0 then "#2E8B57" else "#3FA45E"
			pixels(frond, "#2B6E3F", { { lean * leaf * 3, -leaf * 6 - 6, 2, 7 } })
			pixels(frond, shade, {
				{ lean * leaf * 3 - length, -leaf * 6 - 5, length, 3 },
				{ lean * leaf * 3 + 2, -leaf * 6 - 5, length, 3 },
			})
		end
		local base = if i <= 4 then -8 else 8
		table.insert(motion, function(t)
			frond.Rotation = base + math.sin(t * 1.2 + i) * 5
		end)
	end
	-- Fallen log with wood-grain rings in the lower-left.
	local log = shape(parent, 0.17, 0.86, 1.5)
	pixels(log, "#6E3F24", { { -70, -16, 128, 26 } })
	pixels(log, "#4D2A17", { { -66, -8, 110, 3 }, { -50, 2, 90, 3 }, { -70, 8, 128, 2 } })
	pixels(log, "#8B5332", { { -68, -16, 120, 4 } })
	pixels(log, "#E8C99A", { { 56, -18, 16, 30 } })
	pixels(log, "#C99A62", { { 58, -14, 12, 22 } })
	pixels(log, "#E8C99A", { { 60, -10, 8, 14 } })
	pixels(log, "#B07A44", { { 62, -6, 4, 6 } })
	pixels(log, "#4EC46E", { { -60, -20, 30, 5 }, { -14, -19, 22, 4 }, { 24, -20, 14, 5 } })
	pixels(log, "#F06A8E", { { -36, -26, 10, 5 } })
	pixels(log, "#F3E2C0", { { -33, -21, 3, 5 } })
	-- Extra mossy rocks.
	for _, spot in { { 0.82, 0.92, 1.4 }, { 0.32, 1.05, 1.1 }, { 0.66, 1.12, 1.6 } } do
		local stone = shape(parent, spot[1], spot[2], spot[3])
		pixels(stone, "#7C8C82", { { -20, -12, 40, 14 }, { -14, -20, 28, 8 } })
		pixels(stone, "#A9B8AC", { { -12, -19, 14, 3 }, { -18, -11, 8, 3 } })
		pixels(stone, "#4EC46E", { { -20, -14, 18, 4 }, { 6, -21, 10, 3 } })
	end
	-- Foreground bush clumps in mixed greens.
	for i = 1, 6 do
		local x = if i <= 3 then i * 0.09 - 0.05 else 1.05 - (i - 3) * 0.09
		bush(
			parent,
			motion,
			x,
			1.0 + (i % 2) * 0.12,
			1.1 + (i % 3) * 0.3,
			({ "#2E8B57", "#3FA45E", "#52C077" })[i % 3 + 1]
		)
	end
	-- Pond ripples expanding from the lily pads.
	for i = 1, 2 do
		local ripple = Art.box(water, 0, 0, 10, 4, Color3.new(1, 1, 1))
		ripple.BackgroundTransparency = 1
		ripple.AnchorPoint = Vector2.new(0.5, 0.5)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ripple
		local ring = Instance.new("UIStroke")
		ring.Color = rgb("#E6FAFF")
		ring.Thickness = 1
		ring.Parent = ripple
		table.insert(motion, function(t)
			local f = (t * 0.4 + i * 0.5) % 1
			ripple.Position = UDim2.fromOffset(if i == 1 then -30 else 28, 8)
			ripple.Size = UDim2.fromOffset(10 + f * 60, 4 + f * 14)
			ring.Transparency = 0.2 + f * 0.8
		end)
	end
	-- Golden sun motes drifting over the clearing.
	for i = 1, 16 do
		local mote = Art.box(parent, 0, 0, 2 + i % 2, 2 + i % 2, rgb("#FFF1A8"))
		local x, y = rng:NextNumber(0.25, 0.75), rng:NextNumber()
		table.insert(motion, function(t)
			mote.Position =
				UDim2.fromScale(x + math.sin(t * 0.7 + i) * 0.03, -0.1 + ((y - t * 0.03) % 1) * 0.5)
			mote.BackgroundTransparency = 0.35 + math.sin(t * 1.8 + i) * 0.35
		end)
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
	-- Deep foliage backfill so gaps between crowns show leaves, not sky.
	local shade = Art.box(parent, 0, 0, 0, 0, rgb("#2E7A4B"))
	shade.Position = UDim2.fromScale(0, 0.44)
	shade.Size = UDim2.fromScale(1, 0.5)
	for level = 1, 5 do
		for i = 0, 13 do
			local x = i / 12 + rng:NextNumber(-0.05, 0.05)
			local y = 0.36 + level * 0.114 + rng:NextNumber(-0.06, 0.08)
			do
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

local function vale(parent: Frame, motion: { Motion }, rng: Random, finish: number, height: number)
	-- Distant misty blue peaks, then the side mountain walls, then rolling hills on the horizon.
	for i = 0, 5 do
		ridge(
			parent,
			i / 5 + 0.05,
			0.66,
			1.9 + (i % 2) * 0.5,
			if i % 2 == 0 then "#9CB3CF" else "#8EA7C6",
			"#E6EEF6"
		)
	end
	walls(parent, motion, finish, height)
	for i = 0, 9 do
		local hill = Art.box(parent, 0, 0, 0, 70, rgb(if i % 2 == 0 then "#7FA86A" else "#6E9A5E"))
		hill.AnchorPoint = Vector2.new(0.5, 0)
		hill.Size = UDim2.new(0.22 + (i % 3) * 0.05, 0, 0, 70)
		hill.Position = UDim2.new(i / 9, 0, 0.6, -18 + (i % 3) * 6)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = hill
	end
	strip(parent, 0.67, 260, "#8E9B62")
	-- Ground continues below the band so the fields meet the forest canopy (no sky gap).
	local ground = Art.box(parent, 0, 0, 0, 0, rgb("#7F915B"))
	ground.Position = UDim2.fromScale(0, 0.9)
	ground.Size = UDim2.new(1, 0, 0.1, 126)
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
	-- Grounded fields below the main patchwork, down to the treeline.
	for row = 0, 2 do
		for column = -1, 6 do
			local patch = Art.box(
				parent,
				0,
				0,
				0,
				40,
				rgb(({ "#A9AD6D", "#7F915B", "#6C8A63", "#BBA56B" })[rng:NextInteger(1, 4)])
			)
			patch.Size = UDim2.new(0.164, -3, 0, 38)
			patch.Position = UDim2.new(column * 0.164 + row % 2 * 0.075, 0, 1, row * 42 - 4)
		end
	end
	-- Dry-stone walls between the field rows.
	for row = 0, 8 do
		for k = 0, 23 do
			if (k + row) % 5 ~= 0 then
				local stone = Art.box(parent, 0, 0, 0, 3, rgb(if k % 2 == 0 then "#A7A595" else "#8D8B7D"))
				stone.Size = UDim2.new(1 / 24, -2, 0, 3)
				stone.Position = UDim2.new(k / 24, 0, 0.61, row * 50 - 2)
			end
		end
	end
	-- Winding dirt road from the treeline up to the horizon, narrowing with distance.
	for k = 0, 22 do
		local dirt = Art.box(parent, 0, 0, 0, 0, rgb(if k % 2 == 0 then "#C9A574" else "#B8935F"))
		local width = 8 + (22 - k) * 1.6
		dirt.AnchorPoint = Vector2.new(0.5, 0)
		dirt.Size = UDim2.fromOffset(width, 18)
		dirt.Position = UDim2.new(0.5 + math.sin(k * 0.45) * 0.14 * (1 - k / 30), 0, 1, 110 - k * 18)
	end
	-- Treeline crowns where the fields meet the forest below.
	for i = 0, 11 do
		bush(
			parent,
			motion,
			i / 11,
			1 + 120 / height,
			1.6 + (i % 3) * 0.3,
			({ "#2E8B57", "#277A4B", "#3FA45E" })[i % 3 + 1]
		)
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

local function aurora(parent: Frame, motion: { Motion })
	for j = 1, 3 do
		for i = 0, 23 do
			local x = i / 24
			local wave = math.sin(x * 6 + j * 1.7)
			local ribbon = Art.box(parent, 0, 0, 1, 1, rgb(({ "#66D8B8", "#8EF0C8", "#B299DE" })[j]))
			ribbon.Size = UDim2.new(1 / 24, 1, 0, 14 + wave * 10)
			table.insert(motion, function(t)
				ribbon.Position =
					UDim2.fromScale(x, 0.06 + j * 0.06 + wave * 0.03 + math.sin(t * 0.5 + x * 7 + j) * 0.01)
				ribbon.BackgroundTransparency = 0.62 + math.sin(t * 0.7 + i * 0.35 + j) * 0.14
			end)
		end
	end
	-- Glowing curvature of the horizon far below the upper stratosphere.
	for i = 0, 31 do
		local x = (i + 0.5) / 32
		local glow = Art.box(parent, 0, 0, 1, 1, rgb("#E9A36B"))
		glow.Size = UDim2.new(1 / 32, 1, 0, 5)
		glow.Position = UDim2.fromScale(i / 32, 0.5 + (x - 0.5) ^ 2 * 0.18)
		glow.BackgroundTransparency = 0.55
	end
	-- Shooting stars streaking across now and then.
	for i = 1, 3 do
		local star = Art.box(parent, 0, 0, 1, 1, Color3.new())
		star.BackgroundTransparency = 1
		star.Rotation = 18
		for j = 1, 6 do
			local bit = Art.box(star, -j * 7, 0, 8, 2, rgb("#FFF6D8"))
			bit.BackgroundTransparency = j / 7
		end
		table.insert(motion, function(t)
			local cycle = (t / (5 + i * 1.7) + i * 0.37) % 1
			star.Visible = cycle < 0.18
			if star.Visible then
				local f = cycle / 0.18
				star.Position = UDim2.fromScale(0.1 + i * 0.22 + f * 0.35, 0.04 + i * 0.09 + f * 0.1)
			end
		end)
	end
end

local function skies(
	parent: Frame,
	motion: { Motion },
	index: number,
	rng: Random,
	finish: number,
	height: number,
	chunk: number
)
	local colors = if index == 5
		then { "#D2DEE1", "#F5ECDC", "#FCF6E9" }
		elseif index == 6 then { "#8DA4BC", "#ADBFD0", "#E1E7E9" }
		else { "#43485F", "#505973", "#65748D" }
	if index == 7 and chunk == 0 then
		aurora(parent, motion)
	end
	walls(parent, motion, finish, height)
	for depth = 1, 3 do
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

-- `chunk` numbers the slices of a tall sky band from the top (0 = topmost, the original layout); each
-- slice gets its own cloud scatter so a long band never repeats one pattern.
function Art.populate(
	parent: Frame,
	index: number,
	finish: number,
	height: number,
	chunk: number?
): { Motion }
	local motion = {}
	local slice = chunk or 0
	local rng = Random.new(73 + index * 41 + slice * 7919)
	if index == 1 then
		ferns(parent, motion, rng)
		birds(parent, motion, rng, "#2E5E3E")
	elseif index == 2 then
		timber(parent, motion, rng)
	elseif index == 3 then
		leaves(parent, motion, rng)
	elseif index == 4 then
		vale(parent, motion, rng, finish, height)
	else
		skies(parent, motion, index, rng, finish, height, slice)
	end
	if index <= 3 then
		leafFall(parent, motion, rng)
	end
	return motion
end

return Art
