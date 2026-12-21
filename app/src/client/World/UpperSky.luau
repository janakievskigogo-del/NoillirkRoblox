--!strict
-- The upper sky above 8,000 m, drawn behind the scenery planes. Below 8,000 m it does nothing, so the
-- approved Forest / Village / Sunset Mountain art is untouched. Everything is keyed in metres and
-- crossfades over ~300 m, so colours never jump:
<<<<<<< HEAD
--   8,000 - 11,500 m  rose-amber afterglow thinning to twilight cobalt, wispy cirrus streaks
--  11,500 - 15,000 m  deep indigo; the existing aurora ribbons fade in here and out again at 15 km
--  15,000 m +         velvet space: layered starfield and soft nebulae (SceneArt's moon and ringed
--                     planet already hang in this sky)
=======
--   8,000 - 10,000 m  rose-amber afterglow, wispy cirrus streaks (the last clouds: none above 10 km)
--  10,000 m +         open space ambiance: pixel shooting stars gliding across the upper sky, small
--                     asteroid clusters in slow background parallax, and translucent stardust bands
--                     (indigo, lavender, gold); a faint starfield comes out
--  11,500 - 15,000 m  deep indigo; the existing aurora ribbons fade in here and out again at 15 km
--  15,000 m +         velvet space: the full layered starfield (SceneArt's moon and ringed planet
--                     already hang in this sky)
>>>>>>> 331a5066451e20b31837fdea9228af8f5cf91ecf
-- Like Scenery, a pure function of (c, time) with pooled frames; properties are written on change only.

local Screen = require(script.Parent.Parent.Screen)
local Bands = require(script.Parent.Bands)
local SceneArt = require(script.Parent.SceneArt)

local TRACK_PER_ART: number = SceneArt.TRACK_PER_ART
<<<<<<< HEAD
=======
-- No cloud of any kind above this height (CloudStream.CLEAR_ABOVE); open space ambiance starts here.
local CLEAR_ABOVE = 10000
>>>>>>> 331a5066451e20b31837fdea9228af8f5cf91ecf

local UpperSky = {}

-- Scenery camera height c (art pixels) at `metres`.
local function at(metres: number): number
	return Bands.altitudeToPixels(metres) / TRACK_PER_ART
end
UpperSky.at = at
UpperSky.START = at(8000)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- 0 below metres a, 1 above b (eased), measured in c.
local function ramp(c: number, a: number, b: number): number
	return smooth((c - at(a)) / (at(b) - at(a)))
end
UpperSky.ramp = ramp

-- { metres, top, bottom }; the first key is the inherited 8,000 m sky. Each step is a gentle move.
local KEYS = {
	{ 8300, "#212A68", "#5C5FA4" },
	{ 8900, "#252A6C", "#A07CA0" },
	{ 9600, "#26306E", "#C2928E" }, -- warm rose-amber afterglow on the horizon
	{ 10400, "#22306E", "#A88AA4" },
	{ 11000, "#1E2C6E", "#6E78B4" },
	{ 11500, "#1A266A", "#4560AA" }, -- twilight cobalt
	{ 11800, "#161E5A", "#344694" },
	{ 13000, "#121650", "#28327A" }, -- aurora indigo
	{ 14700, "#0F1240", "#20285E" },
	{ 15000, "#0C0C30", "#1C1C4C" },
	{ 15300, "#09081F", "#170F36" }, -- velvet space
	{ 20000, "#07061A", "#120C2A" },
}

-- Aurora ribbons (SceneArt sprites) now live in the 11.5 - 15 km window: { in0, in1, out0, out1 } in c.
UpperSky.SHOW = {
	auroraA = { at(11350), at(11650), at(15000), at(15300) },
	auroraB = { at(11450), at(11750), at(15000), at(15300) },
}

type Key = { c: number, top: Color3, bottom: Color3 }

local function seed(i: number, salt: number): number
	local h = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
	return h - math.floor(h)
end

local function quantize(alpha: number): number
	return math.round(math.clamp(alpha, 0, 1) * 48) / 48
end

type Dot = { frame: Frame, x: number, y: number, w: number, h: number, alpha: number, color: Color3? }

function UpperSky.create(parent: Frame, baseTop: Color3, baseBottom: Color3)
	local keys: { Key } = { { c = UpperSky.START, top = baseTop, bottom = baseBottom } }
	for _, row in KEYS do
		table.insert(keys, { c = at(row[1]), top = Color3.fromHex(row[2]), bottom = Color3.fromHex(row[3]) })
	end
	local last = keys[#keys]

	local root = Screen.frame(parent, { Name = "UpperSky", Size = UDim2.fromScale(1, 1), ZIndex = 1, Visible = false })

	local function dot(name: string, color: string, z: number, round: boolean?): Dot
		local frame = Screen.frame(root, {
			Name = name,
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.fromHex(color),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Visible = false,
			ZIndex = z,
		})
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = frame
		end
		return { frame = frame, x = math.huge, y = math.huge, w = -1, h = -1, alpha = -1 }
	end
	local function place(d: Dot, x: number, y: number, alpha: number, w: number, h: number)
		alpha = quantize(alpha)
		local visible = alpha > 0
		if d.frame.Visible ~= visible then
			d.frame.Visible = visible
		end
		if not visible then
			d.alpha = 0
			return
		end
		if alpha ~= d.alpha then
			d.alpha = alpha
			d.frame.BackgroundTransparency = 1 - alpha
		end
		x, y, w, h = math.round(x), math.round(y), math.round(w), math.round(h)
		if x ~= d.x or y ~= d.y then
			d.x, d.y = x, y
			d.frame.Position = UDim2.fromOffset(x, y)
		end
		if w ~= d.w or h ~= d.h then
			d.w, d.h = w, h
			d.frame.Size = UDim2.fromOffset(w, h)
		end
	end

<<<<<<< HEAD
	-- Cirrus: long one-pixel wisps that warm with the afterglow, then cool to pale lavender.
	local cirrus: { Dot } = {}
	for i = 1, 12 do
		cirrus[i] = dot("Cirrus", "#F6D6DA", 2)
	end
	local warmWisp, coolWisp = Color3.fromHex("#FBDCD6"), Color3.fromHex("#C9D3F6")

	-- Nebulae: each a stack of faint nested ellipses, so the glow steps softly toward its core.
	local NEBULA = { "#7A3FA0", "#2F6FA8", "#A0407A" }
	local NEBULA_STEPS = { 1, 0.78, 0.56, 0.36 }
	local nebulae: { { Dot } } = {}
	for i = 1, #NEBULA do
		nebulae[i] = {}
		for j = 1, #NEBULA_STEPS do
			nebulae[i][j] = dot("Nebula", NEBULA[i], 1, true)
=======
	-- One pool of twelve one-pixel streaks: long cirrus wisps up to 10 km (warming with the afterglow, then
	-- cooling to pale lavender), and above it three pixel shooting stars of four pieces each (a head and a
	-- three-step tail). The two never show at the same height.
	local streaks: { Dot } = {}
	for i = 1, 12 do
		streaks[i] = dot("SkyStreak", "#F6D6DA", 2)
	end
	local warmWisp, coolWisp = Color3.fromHex("#FBDCD6"), Color3.fromHex("#C9D3F6")
	local function tint(d: Dot, color: Color3)
		if d.color ~= color then
			d.color = color
			d.frame.BackgroundColor3 = color
		end
	end
	-- Shooting-star pieces, head to tail: { colour, opacity }.
	local METEOR = {
		{ Color3.fromHex("#FFFFFF"), 1 },
		{ Color3.fromHex("#FFF2CC"), 0.8 },
		{ Color3.fromHex("#F2CF8C"), 0.5 },
		{ Color3.fromHex("#BBA6F2"), 0.25 },
	}
	-- { period (s), phase offset (s) }: staggered, so a star crosses every few seconds but never two at once.
	local METEOR_TIMES = { { 7.0, 1.3 }, { 9.4, 5.6 }, { 11.8, 9.9 } }
	local METEOR_SECONDS = 0.85

	-- Stardust bands: three soft translucent wisps (indigo, lavender, gold), each four overlapping ellipses
	-- strung along a gently tilted axis, so the glow is lumpy and dusty rather than one smooth blob. Each ellipse
	-- fades out towards both ends, so the overlaps melt into one band with no hard capsule edges.
	local DUST = {
		{ color = "#5A5FD8", x = 0.3, y = 0.2, len = 0.62, thick = 0.075, tilt = -7, alpha = 0.13 },
		{ color = "#B496F0", x = 0.72, y = 0.36, len = 0.5, thick = 0.06, tilt = 6, alpha = 0.12 },
		{ color = "#EDBE6E", x = 0.46, y = 0.1, len = 0.44, thick = 0.045, tilt = -3, alpha = 0.11 },
	}
	local DUST_FEATHER = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	-- Along-axis offset, length and thickness of each ellipse in a band (fractions of the band).
	local DUST_PUFFS = { { -0.32, 0.42, 0.62 }, { -0.1, 0.46, 1 }, { 0.12, 0.4, 0.8 }, { 0.33, 0.36, 0.55 } }
	local dust: { { Dot } } = {}
	for i, band in DUST do
		dust[i] = {}
		for j = 1, #DUST_PUFFS do
			local d = dot("StardustWisp", band.color, 1, true)
			d.frame.Rotation = band.tilt
			local feather = Instance.new("UIGradient")
			feather.Transparency = DUST_FEATHER
			feather.Parent = d.frame
			dust[i][j] = d
		end
	end

	-- Asteroid clusters: chunky pixel rocks (a big rock with a lit cap, a mid and a small one) shaded lit
	-- top-left to dark bottom-right in hard pixel steps. { lane x, base y, parallax, sway phase, mirrored }.
	local ROCK_SHADE = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#B4AACF")),
		ColorSequenceKeypoint.new(0.4, Color3.fromHex("#B4AACF")),
		ColorSequenceKeypoint.new(0.401, Color3.fromHex("#6F6791")),
		ColorSequenceKeypoint.new(0.74, Color3.fromHex("#6F6791")),
		ColorSequenceKeypoint.new(0.741, Color3.fromHex("#3C3654")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#3C3654")),
	})
	local CLUSTERS = {
		{ x = 0.13, y = 0.16, f = 0.045, phase = 0, flip = false, alpha = 0.95 },
		{ x = 0.86, y = 0.52, f = 0.035, phase = 2.1, flip = true, alpha = 0.9 },
		{ x = 0.27, y = 0.7, f = 0.022, phase = 4.4, flip = false, alpha = 0.7 },
	}
	-- Rock pieces in art pixels: { x, y, w, h, shaded } from the cluster's anchor (the big rock's top-left).
	local ROCKS = { { 0, 1, 4, 3, true }, { 1, 0, 2, 1, false }, { 6, 3, 2, 2, true }, { -3, 5, 1, 1, true } }
	local rocks: { { Dot } } = {}
	for i = 1, #CLUSTERS do
		rocks[i] = {}
		for j, piece in ROCKS do
			local d = dot("Asteroid", if piece[5] then "#FFFFFF" else "#CFC6E6", 4)
			d.frame.AnchorPoint = Vector2.zero
			if piece[5] then
				local shade = Instance.new("UIGradient")
				shade.Rotation = 45
				shade.Color = ROCK_SHADE
				shade.Parent = d.frame
			end
			rocks[i][j] = d
>>>>>>> 331a5066451e20b31837fdea9228af8f5cf91ecf
		end
	end

	-- Deep starfield: three parallax layers.
	local STAR_COLORS = { "#FFFFFF", "#CFE2FF", "#FFE9B8" }
	local stars: { Dot } = {}
	for i = 1, 42 do
		stars[i] = dot("DeepStar", STAR_COLORS[i % 3 + 1], 3)
	end

	local function sky(c: number): (Color3, Color3)
		if c >= last.c then
			return last.top, last.bottom
		end
		for i = 2, #keys do
			local b = keys[i]
			if c <= b.c then
				local a = keys[i - 1]
				local u = smooth((c - a.c) / (b.c - a.c))
				return a.top:Lerp(b.top, u), a.bottom:Lerp(b.bottom, u)
			end
		end
		return last.top, last.bottom
	end

	local function update(width: number, height: number, c: number, t: number, k: number)
		local active = c > UpperSky.START
		if root.Visible ~= active then
			root.Visible = active
		end
		if not active then
			return
		end

<<<<<<< HEAD
		-- Cirrus streaks, 8.0 - 11.5 km.
		local wisps = ramp(c, 8000, 8300) * (1 - ramp(c, 11200, 11500))
		local warmth = ramp(c, 8600, 9600) * (1 - ramp(c, 10000, 11200))
		local wispColor = coolWisp:Lerp(warmWisp, warmth)
		for i, d in cirrus do
			local bx, by = seed(i, 21), seed(i, 22)
			local span = height + 40
			local y = (by * span + (c - UpperSky.START) * 0.5 * k) % span - 20
			local edge = math.min(1, (y + 20) / 60, (span - 20 - y) / 60)
			local x = ((bx + t * 0.003 * (1 + bx)) % 1.4 - 0.2) * width
			local alpha = if wisps > 0 then wisps * math.max(0, edge) * (0.18 + 0.2 * seed(i, 23)) else 0
			if d.color ~= wispColor and alpha > 0 then
				d.color = wispColor
				d.frame.BackgroundColor3 = wispColor
			end
			place(d, x, y, alpha, (30 + 90 * seed(i, 24)) * k, k)
=======
		-- Cirrus streaks, 8.0 - 10.0 km: thinned out completely by 10,000 m.
		local open = c >= at(CLEAR_ABOVE)
		local ambiance = ramp(c, CLEAR_ABOVE, CLEAR_ABOVE + 500)
		if not open then
			local wisps = ramp(c, 8000, 8300) * (1 - ramp(c, CLEAR_ABOVE - 400, CLEAR_ABOVE))
			local warmth = ramp(c, 8600, 9600) * (1 - ramp(c, 10000, 11200))
			local wispColor = coolWisp:Lerp(warmWisp, warmth)
			for i, d in streaks do
				local bx, by = seed(i, 21), seed(i, 22)
				local span = height + 40
				local y = (by * span + (c - UpperSky.START) * 0.5 * k) % span - 20
				local edge = math.min(1, (y + 20) / 60, (span - 20 - y) / 60)
				local x = ((bx + t * 0.003 * (1 + bx)) % 1.4 - 0.2) * width
				local alpha = if wisps > 0 then wisps * math.max(0, edge) * (0.18 + 0.2 * seed(i, 23)) else 0
				if alpha > 0 then
					tint(d, wispColor)
				end
				place(d, x, y, alpha, (30 + 90 * seed(i, 24)) * k, k)
			end
		else
			-- Shooting stars glide across the upper sky on a shallow slope, each on its own staggered clock. The
			-- head leads; the tail steps up one art pixel per piece behind it and fades to lavender. Every piece
			-- sits on the art-pixel grid. Reduce Motion shows none.
			for star, times in METEOR_TIMES do
				local clock = t + times[2]
				local cycle = math.floor(clock / times[1])
				local u = (clock % times[1]) / METEOR_SECONDS
				local live = u < 1 and not Screen.reduceMotion and ambiance > 0
				local env = if live then math.sin(math.pi * u) ^ 0.5 * ambiance else 0
				local salt = star * 7 + cycle * 13
				local dir = if seed(salt, 3) < 0.5 then -1 else 1
				local travel = (0.2 + 0.12 * seed(salt, 4)) * width
				local slope = 0.2 + 0.1 * seed(salt, 5)
				local x0 = (0.14 + 0.72 * seed(salt, 1)) * width - dir * travel / 2
				local y0 = (0.05 + 0.26 * seed(salt, 2)) * height
				local hx = math.round((x0 + dir * travel * u) / k) * k
				local hy = math.round((y0 + slope * travel * u) / k) * k
				local piece = math.max(2, math.round(1 / slope)) * k
				for j, look in METEOR do
					local d = streaks[(star - 1) * #METEOR + j]
					tint(d, look[1])
					if j == 1 then
						place(d, hx, hy, env, k, k)
					else
						-- The tail grows out behind the head over the first moments of the glide.
						local grown = math.clamp(u * METEOR_SECONDS / (0.07 * (j - 1)), 0, 1)
						local back = (j - 1.5) * piece + k * 0.5
						place(d, hx - dir * back, hy - (j - 2) * k, env * look[2] * grown, piece, k)
					end
				end
			end
>>>>>>> 331a5066451e20b31837fdea9228af8f5cf91ecf
		end

		local space = ramp(c, 15000, 15300)
		local depth = c - at(15000)
<<<<<<< HEAD

		for i, stack in nebulae do
			local x = width * (0.18 + (i - 1) * 0.32 + 0.04 * math.sin(t * 0.02 + i))
			local y = height * (0.22 + 0.18 * seed(i, 31)) - depth * 0.01 * k
			local w, h = width * (0.42 + 0.12 * seed(i, 32)), height * (0.22 + 0.1 * seed(i, 33))
			for j, d in stack do
				local scale = NEBULA_STEPS[j]
				place(d, x, y, space * 0.045, w * scale, h * scale)
=======
		local beyond = c - at(CLEAR_ABOVE)

		-- Stardust bands: very far, so they barely move with the climb; they breathe softly and wrap round.
		local dustAlpha = ramp(c, CLEAR_ABOVE, CLEAR_ABOVE + 1000)
		for i, band in DUST do
			local span = height * 1.6
			local cy = (band.y * span + beyond * 0.008 * k) % span - height * 0.3
			local edge = math.clamp(math.min(cy + height * 0.3, height * 1.3 - cy) / (height * 0.3), 0, 1)
			local cx = width * (band.x + 0.03 * math.sin(t * 0.015 + i * 2))
			local length, thick = width * band.len, height * band.thick
			local angle = math.rad(band.tilt)
			local glow = band.alpha * (0.85 + 0.15 * math.sin(t * 0.3 + i * 2)) * dustAlpha * edge
			for j, d in dust[i] do
				local puff = DUST_PUFFS[j]
				local along = puff[1] * length
				place(
					d,
					cx + along * math.cos(angle),
					cy + along * math.sin(angle) + thick * 0.15 * math.sin(i * 3 + j * 1.7),
					glow,
					length * puff[2],
					thick * puff[3]
				)
			end
		end

		-- Asteroid clusters in side lanes: slow background parallax with the climb, a lazy sway, and they wrap
		-- through the upper sky. Positions snap to the art-pixel grid.
		for i, cluster in CLUSTERS do
			local span = height * 0.8 + 16 * k
			local y = (cluster.y * span + beyond * cluster.f * k) % span - 8 * k
			local edge = math.clamp(math.min(y + 8 * k, span - 8 * k - y) / (8 * k), 0, 1)
			local x = width * cluster.x + math.sin(t * 0.05 + cluster.phase) * width * 0.03
			local bob = math.sin(t * 0.4 + cluster.phase) * k * 0.6
			local alpha = ambiance * cluster.alpha * edge
			for j, rock in ROCKS do
				local px = if cluster.flip then -(rock[1] + rock[3]) else rock[1]
				place(
					rocks[i][j],
					math.round((x + px * k) / k) * k,
					math.round((y + bob + rock[2] * k) / k) * k,
					alpha,
					rock[3] * k,
					rock[4] * k
				)
>>>>>>> 331a5066451e20b31837fdea9228af8f5cf91ecf
			end
		end

		local PARALLAX = { 0.02, 0.05, 0.09 }
		for i, d in stars do
			local layer = i % 3 + 1
			local bx, by = seed(i, 41), seed(i, 42)
			local y = (by * height + depth * PARALLAX[layer] * k) % height
			local glow = 0.45 + 0.55 * math.sin(t * (0.8 + bx * 2.2) + i * 1.7) ^ 2
			local size = if layer == 3 and i % 4 == 0 then 2 * k else k
<<<<<<< HEAD
			place(d, width * bx, y, space * glow * (0.5 + 0.25 * layer), size, size)
=======
			-- A faint share of the starfield comes out with open space at 10 km; all of it from 15 km.
			local starry = math.max(space, ambiance * 0.45)
			place(d, width * bx, y, starry * glow * (0.5 + 0.25 * layer), size, size)
>>>>>>> 331a5066451e20b31837fdea9228af8f5cf91ecf
		end

	end

	return { update = update, sky = sky, root = root }
end

return UpperSky
