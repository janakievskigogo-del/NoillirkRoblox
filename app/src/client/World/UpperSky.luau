--!strict
-- The upper sky above 8,000 m, drawn behind the scenery planes. Below 8,000 m it does nothing, so the
-- approved Forest / Village / Sunset Mountain art is untouched. Everything is keyed in metres and
-- crossfades over ~300 m, so colours never jump:
--   8,000 - 11,500 m  rose-amber afterglow thinning to twilight cobalt, wispy cirrus streaks
--  11,500 - 15,000 m  deep indigo; the existing aurora ribbons fade in here and out again at 15 km
--  15,000 m +         velvet space: layered starfield and soft nebulae (SceneArt's moon and ringed
--                     planet already hang in this sky)
-- Like Scenery, a pure function of (c, time) with pooled frames; properties are written on change only.

local Screen = require(script.Parent.Parent.Screen)
local Bands = require(script.Parent.Bands)
local SceneArt = require(script.Parent.SceneArt)

local TRACK_PER_ART: number = SceneArt.TRACK_PER_ART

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
		end

		local space = ramp(c, 15000, 15300)
		local depth = c - at(15000)

		for i, stack in nebulae do
			local x = width * (0.18 + (i - 1) * 0.32 + 0.04 * math.sin(t * 0.02 + i))
			local y = height * (0.22 + 0.18 * seed(i, 31)) - depth * 0.01 * k
			local w, h = width * (0.42 + 0.12 * seed(i, 32)), height * (0.22 + 0.1 * seed(i, 33))
			for j, d in stack do
				local scale = NEBULA_STEPS[j]
				place(d, x, y, space * 0.045, w * scale, h * scale)
			end
		end

		local PARALLAX = { 0.02, 0.05, 0.09 }
		for i, d in stars do
			local layer = i % 3 + 1
			local bx, by = seed(i, 41), seed(i, 42)
			local y = (by * height + depth * PARALLAX[layer] * k) % height
			local glow = 0.45 + 0.55 * math.sin(t * (0.8 + bx * 2.2) + i * 1.7) ^ 2
			local size = if layer == 3 and i % 4 == 0 then 2 * k else k
			place(d, width * bx, y, space * glow * (0.5 + 0.25 * layer), size, size)
		end

	end

	return { update = update, sky = sky, root = root }
end

return UpperSky
