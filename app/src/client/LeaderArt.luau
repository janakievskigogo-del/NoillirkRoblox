--!strict
-- Everything drawn for the TOP 100 window: the four skies, the clouds, the podium, plaques and rows. All of it is plain
-- Frames on whole pixels. Same drawings as docs/leaders_preview/src/leaders.js.

local RankArt = require(script.Parent.RankArt)
local RewardArt = require(script.Parent.RewardArt)
local Screen = require(script.Parent.Screen)
local Skin = require(script.Parent.Skin)
local Ui = require(script.Parent.Ui)
local kit = Skin.kit
local rect, oct = kit.rect, kit.oct

type Board = {
	key: string,
	tab: string,
	short: string,
	title: string,
	icon: string,
	face: string,
	color: Color3,
	rim: { string }, -- the podium's thin frame
}
local BOARDS: { Board } = {
	{
		key = "rank",
		tab = "RANKED",
		short = "RANK",
		title = "TOP RANKED",
		icon = "crest",
		face = "violet",
		color = Color3.fromHex("#DCB8FF"),
		rim = { "#cba7f8", "#7446b8" },
	},
	{
		key = "time",
		tab = "TIME PLAYED",
		short = "TIME",
		title = "MOST TIME PLAYED",
		icon = "clock",
		face = "cyan",
		color = Color3.fromHex("#7FEAF0"),
		rim = { "#85e9ec", "#2fa7b4" },
	},
	{
		key = "true",
		tab = "TRUE NOILLIRK",
		short = "TRUE",
		title = "MOST TRUE NOILLIRKS",
		icon = "prism",
		face = "coral",
		color = Color3.fromHex("#FF9FC8"),
		rim = { "#ff7aaa", "#b01f56" },
	},
	{
		key = "robux",
		tab = "ROBUX SPENT",
		short = "ROBUX",
		title = "MOST ROBUX SPENT",
		icon = "robux",
		face = "silver",
		color = Color3.fromHex("#DFE5EF"),
		rim = { "#d2d8e3", "#7d879b" },
	},
}

type Scene = { sky: { string }, ray: string, cloud: { string }, far: { string } }
local SCENES: { [string]: Scene } = {
	rank = {
		sky = { "#120c2e", "#1b1244", "#2a1a63", "#43297f", "#6a3f9c", "#9a5fb4" },
		ray = "#c79aff",
		cloud = { "#e9d8ff", "#b79be6", "#7f64ba" },
		far = { "#33205f", "#251748" },
	},
	time = {
		sky = { "#3a2a6e", "#6b3a86", "#a84a86", "#e0687a", "#f79468", "#ffc278" },
		ray = "#fff0b0",
		cloud = { "#fff3dc", "#ffc9a0", "#e08a7c" },
		far = { "#7d3a72", "#5b2b63" },
	},
	["true"] = {
		sky = { "#07061a", "#120a33", "#240f52", "#451669", "#7a1f78", "#b8327f" },
		ray = "#ff8fd0",
		cloud = { "#ffd9f0", "#ee86c0", "#9c3f8d" },
		far = { "#3a1358", "#260c42" },
	},
	robux = {
		sky = { "#0b0e16", "#151a26", "#232a3a", "#384154", "#566075", "#828da3" },
		ray = "#eef3ff",
		cloud = { "#eef2f8", "#c0c8d6", "#8791a6" },
		far = { "#2a3243", "#1c2230" },
	},
}
local function mix(a: string, b: string, t: number): string
	return "#" .. Color3.fromHex(a):Lerp(Color3.fromHex(b), t):ToHex()
end
local function index(key: string): number
	for i, board in BOARDS do
		if board.key == key then
			return i
		end
	end
	return 1
end
local function random(): number
	return kit.dice(10000) / 10000
end

-- Flat bands of sky, each a quarter of the way to the next colour.
local function skyAt(scene: Scene, j: number, h: number): string
	local t = math.clamp(j / h, 0, 0.9999) * (#scene.sky - 1)
	local band = math.floor(t)
	return mix(scene.sky[band + 1], scene.sky[band + 2], math.floor((t - band) * 4) / 4)
end

-- picture: the board; thick: how high its light stands.
Skin.register("leadersky", function(_, w: number, h: number, o: any)
	local key, light = o.picture, o.thick
	local scene = SCENES[key]
	for j = 0, h - 1 do
		rect(0, j, w, 1, skyAt(scene, j, h))
	end
	kit.seed(71 + (index(key) - 1) * 31 + w)
	if key ~= "time" then
		for _ = 1, math.floor(w * h / 230) do
			local x, y = 3 + kit.dice(w - 6), 3 + kit.dice(math.floor(h * 0.62))
			local base = skyAt(scene, y, h)
			if random() < 0.14 then
				local arm = mix(base, "#ffffff", 0.5)
				rect(x - 1, y, 3, 1, arm)
				rect(x, y - 1, 1, 3, arm)
				rect(x, y, 1, 1, "#ffffff")
			else
				rect(x, y, 1, 1, mix(base, "#ffffff", 0.6))
			end
		end
	else
		local r = math.round(w * 0.2)
		for j = -r, r do
			local cut = j > r * 0.1 and math.floor(j - r * 0.1) % 6 < math.min(3, 1 + math.floor(j / r * 3))
			local y = light + j + 2
			if not cut and y >= 0 and y < h then
				local half = math.floor(math.sqrt(r * r - j * j))
				rect(
					w // 2 - half,
					y,
					2 * half + 1,
					1,
					if j < -r * 0.35 then "#fff6c8" elseif j < r * 0.3 then "#ffe79a" else "#ffd27a"
				)
			end
		end
		for _, streak in
			{ { 0.03, 0.16, 0.24 }, { 0.73, 0.1, 0.22 }, { 0.8, 0.3, 0.17 }, { 0.03, 0.36, 0.15 } }
		do
			local x, y, long = math.floor(streak[1] * w), math.floor(streak[2] * h), math.floor(streak[3] * w)
			rect(x + 2, y, long - 4, 1, "#ffd9b8")
			rect(x, y + 1, long, 1, "#f7a58e")
			rect(x + 5, y - 1, math.floor(long * 0.45), 1, "#fff0dc")
		end
	end
	if key == "true" then
		-- A small far planet.
		local x, y = math.floor(w * 0.88), math.floor(h * 0.31)
		oct(x - 2, y - 2, 5, 5, 1, "#7fc4ee")
		rect(x - 1, y - 2, 2, 1, "#d6f4ff")
		rect(x - 2, y - 1, 2, 1, "#d6f4ff")
		rect(x, y + 2, 2, 1, "#4f86c4")
		rect(x + 1, y + 1, 2, 1, "#4f86c4")
	end
	-- What stands far away.
	for l = 0, 1 do
		for i = 0, w - 1 do
			local z, y = i + l * 37, 0
			if key == "robux" then
				local t = (z * (if l == 1 then 1 else 1.3)) % 13
				y = h * (if l == 1 then 0.74 else 0.66) - math.max(0, 9 - math.abs(t - 6.5) * 1.7)
			else
				local wave = math.abs((z / (if l == 1 then 17 else 23)) % 2 - 1)
				y = h * (if l == 1 then 0.75 else 0.66)
					- wave * h * (if l == 1 then 0.1 else 0.15)
					- 2 * math.sin(z / 3.1)
			end
			y = math.floor(y)
			rect(i, y, 1, 1, mix(scene.far[l + 1], scene.cloud[2], 0.35))
			rect(i, y + 1, 1, h - y - 1, scene.far[l + 1])
		end
	end
end)

-- A row of clouds, flat at the bottom. thick: how high they pile up.
Skin.register("leadercloud", function(_, w: number, h: number, o: any)
	local colors, up = SCENES[o.picture].cloud, o.thick
	kit.seed(o.seed)
	local balls: { { number } } = {}
	local x = -3
	while x < w + 6 do
		table.insert(balls, { x, h - up * 0.35 - random() * up * 0.35, 3.5 + random() * up * 0.34 })
		x += 5 + kit.dice(4)
	end
	local low = mix(colors[2], colors[3], 0.5)
	for i = 0, w - 1 do
		local depth = -1
		for j = 0, h - 1 do
			local inside = j > h - up * 0.3
			for _, ball in balls do
				if inside then
					break
				end
				local dx, dy = i - ball[1], j - ball[2]
				inside = dx * dx + dy * dy < ball[3] * ball[3]
			end
			depth = if inside then depth + 1 else -1
			if inside then
				kit.set(
					i,
					j,
					if depth < 1
						then "#ffffff"
						elseif depth < 3 then colors[1]
						elseif depth < 6 then colors[2]
						else low
				)
			end
		end
	end
end)

-- The thin frame over the podium's edge.
Skin.register("leaderrim", function(_, w: number, h: number, o: any)
	local rim = BOARDS[index(o.picture)].rim
	local function ring(inset: number, light: string, dark: string)
		rect(inset, inset, w - 2 * inset, 1, light)
		rect(inset, inset, 1, h - 2 * inset, light)
		rect(inset, h - 1 - inset, w - 2 * inset, 1, dark)
		rect(w - 1 - inset, inset, 1, h - 2 * inset, dark)
	end
	local line = "#1c0e08"
	ring(0, line, line)
	ring(1, rim[1], rim[2])
	ring(2, line, line)
	for _, x in { 0, w - 1 } do
		for _, y in { 0, h - 1 } do
			local sx, sy = if x == 0 then 1 else -1, if y == 0 then 1 else -1
			rect(x, y, 1, 1, "#141e30")
			rect(x + sx, y + sy, 1, 1, line)
		end
	end
end)

local DIGITS = {
	{ "..##.", ".###.", "####.", "..##.", "..##.", "..##.", "#####" },
	{ "####.", "#####", "...##", ".###.", "##...", "#####", "#####" },
	{ "####.", "#####", "...##", ".###.", "...##", "#####", "####." },
}
-- Gold, silver and bronze are the ranks' own metals (RankArt's tiers).
local METAL = { 4, 3, 2 }
local function digits(place: number, x: number, y: number, zoom: number, ink: string)
	for j, row in DIGITS[place] do
		for i = 1, #row do
			if row:sub(i, i) == "#" then
				rect(x + (i - 1) * zoom, y + (j - 1) * zoom, zoom, zoom, ink)
			end
		end
	end
end
-- rank: the place it is for, 1 to 3.
Skin.register("pedestal", function(_, w: number, h: number, o: any)
	local m = RankArt.metal(METAL[o.rank])
	oct(0, 0, w, 6, 1, m.K)
	rect(1, 1, w - 2, 1, m.hi)
	rect(1, 2, w - 2, 2, m.lt)
	rect(1, 4, w - 2, 1, m.dk)
	rect(2, 6, w - 4, h - 6, m.K)
	rect(3, 6, w - 6, h - 6, m.md)
	rect(3, 6, 1, h - 6, m.hi)
	rect(4, 6, 2, h - 6, m.lt)
	rect(w - 12, 6, 2, h - 6, m.sh)
	rect(w - 10, 6, 7, h - 6, m.dk)
	rect(3, 6, w - 6, 1, m.sh)
	local x, y = math.round((w - 10) / 2), if o.rank == 1 then 11 else 9
	digits(o.rank, x, y + 1, 2, m.hi)
	digits(o.rank, x, y, 2, m.sh)
end)
Skin.register("plaque", function(_, w: number, h: number, o: any)
	local m = RankArt.metal(METAL[o.rank])
	oct(0, 0, w, h, 1, m.K)
	rect(1, 1, w - 2, h - 2, "#141e31")
	rect(2, 1, w - 4, 1, "#0b1120")
	rect(1, h - 1, w - 2, 1, m.lt)
end)
-- A dark row: edge is its rim, tone its face.
Skin.register("leaderrow", function(_, w: number, h: number, o: any)
	oct(0, 0, w, h, 1, "#0a0f19")
	rect(2, 1, w - 4, h - 2, o.edge)
	rect(1, 2, w - 2, h - 4, o.edge)
	rect(2, 2, w - 4, h - 4, o.tone)
	rect(2, 2, w - 4, 1, mix(o.tone, "#ffffff", 0.08))
end)
Skin.register("leadersign", function(_, w: number, h: number)
	oct(0, 0, w, h, 1, "#1c0e08")
	rect(1, 1, w - 2, h - 2, "#1b2742")
	rect(1, 1, w - 2, 1, "#33415f")
end)

local LeaderArt = { boards = BOARDS, scenes = SCENES }

function LeaderArt.board(key: string): Board
	return BOARDS[index(key)]
end

-- Paints a piece at once, w by h cells of `cell` px, with its corner on a point.
function LeaderArt.put(
	parent: Instance,
	kind: string,
	x: number,
	y: number,
	w: number,
	h: number,
	cell: number,
	options: { [string]: any }?,
	z: number?
): Frame
	local root = Screen.frame(parent, {
		Name = "Art",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w * cell, h * cell),
		ZIndex = z or 1,
	})
	for i, r in Skin.art(kind, "forest", w, h, (options or {}) :: any) do
		Screen.frame(root, {
			Name = "Px",
			Position = UDim2.fromOffset(r.x * cell, r.y * cell),
			Size = UDim2.fromOffset(r.w * cell, r.h * cell),
			BackgroundColor3 = r.color,
			BackgroundTransparency = r.clear,
			ZIndex = i,
		})
	end
	return root
end

local function strip(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: string,
	clear: number,
	z: number
): Frame
	return Screen.frame(parent, {
		Name = "Glow",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = Color3.fromHex(color),
		BackgroundTransparency = clear,
		ZIndex = z,
	})
end

-- The light over a sky: rays from behind the first place, and the board's own weather.
function LeaderArt.light(
	parent: Instance,
	key: string,
	w: number,
	h: number,
	light: number,
	cell: number,
	z: number
)
	local scene = SCENES[key]
	local middle = w / 2
	local STEP = 3 -- cells: how high one strip of rays is
	local function lit(i: number, y: number): boolean
		return (math.atan2(y - light, i - middle) / math.pi * 9) % 2 < 1
	end
	for j = 0, h - 1, STEP do
		local y = j + STEP / 2
		local tall = math.min(STEP, h - j)
		local clear = 1 - math.max(0.03, 0.17 - math.abs(y - light) / w * 0.12)
		-- One frame per strip: its rays are cut out of it by a gradient with hard edges.
		local keys = { NumberSequenceKeypoint.new(0, if lit(0.5, y) then clear else 1) }
		local last = lit(0.5, y)
		for i = 1, w - 1 do
			local now = lit(i + 0.5, y)
			if now ~= last and #keys < 18 then
				local at = i / w
				table.insert(keys, NumberSequenceKeypoint.new(at - 0.0005, if last then clear else 1))
				table.insert(keys, NumberSequenceKeypoint.new(at, if now then clear else 1))
				last = now
			end
		end
		table.insert(keys, NumberSequenceKeypoint.new(1, if last then clear else 1))
		local ray = strip(parent, 0, j * cell, w * cell, tall * cell, scene.ray, 0, z)
		Ui.make("UIGradient", { Transparency = NumberSequence.new(keys), Parent = ray })
	end
	if key == "rank" then
		-- Two ribbons of northern light.
		for b = 0, 1 do
			for i = 0, w - 1, 3 do
				local y =
					math.floor(h * (0.13 + b * 0.13) + 4 * math.sin(i / 11 + b * 2) + 3 * math.sin(i / 23))
				local tall = math.floor(11 + 5 * math.sin(i / 6 + b))
				local wide = math.min(3, w - i)
				local color = if b == 1 then "#7df5d6" else "#c48bff"
				local ribbon = strip(parent, i * cell, y * cell, wide * cell, tall * cell, color, 0, z + 1)
				Ui.make("UIGradient", {
					Rotation = 90,
					Transparency = NumberSequence.new(0.55, 1),
					Parent = ribbon,
				})
			end
		end
	elseif key == "true" then
		-- Three soft star clouds, each of four ovals inside one another.
		for n, spot in { { 0.2, 0.3, 0.22 }, { 0.78, 0.22, 0.2 }, { 0.55, 0.44, 0.24 } } do
			for ring = 1, 4 do
				local r = spot[3] * w * ring / 4
				local high = r / 1.7
				for j = -math.floor(high / 2) * 2, high, 2 do
					local half = math.floor(r * math.sqrt(math.max(0, 1 - (j / high) ^ 2)))
					local x0 = math.max(0, math.floor(spot[1] * w) - half)
					local x1 = math.min(w, math.floor(spot[1] * w) + half)
					local y = math.floor(spot[2] * h) + j
					if x1 - x0 > 1 and y >= 0 then
						local color = if n == 2 then "#6aa8ff" else "#ff6fc4"
						strip(parent, x0 * cell, y * cell, (x1 - x0) * cell, 2 * cell, color, 0.93, z + 1)
					end
				end
			end
		end
	elseif key == "robux" then
		-- Four beams that lean towards the middle.
		for _, from in { 0.08, 0.27, 0.72, 0.91 } do
			for j = 0, math.floor(h * 0.7), 3 do
				local x = math.floor(from * w + (middle - from * w) * j / h * 0.35)
				local wide = math.min(5 + math.floor(j * 0.05), w - x)
				local clear = 1 - 0.13 * (1 - j / (h * 0.7))
				strip(parent, x * cell, j * cell, wide * cell, 3 * cell, "#f4f8ff", clear, z + 1)
			end
		end
	end
end

-- As much of a name as fits.
function LeaderArt.clip(words: string, size: number, most: number): string
	if RewardArt.width(words, size) <= most then
		return words
	end
	local n = #words
	while n > 1 and RewardArt.width(words:sub(1, n) .. "…", size) > most do
		n -= 1
	end
	return words:sub(1, n) .. "…"
end

-- A board's picture and a number: centred on x, or ending there. Returns how wide they are.
function LeaderArt.amount(
	parent: Instance,
	board: Board,
	words: string,
	x: number,
	y: number,
	size: number,
	cell: number,
	color: Color3,
	right: boolean?
): number
	local wide, icon, gap = RewardArt.width(words, size), 11 * cell, math.round(size * 0.3)
	local left = math.round(if right then x - wide - icon - gap else x - (wide + icon + gap) / 2)
	RewardArt.icon(parent, board.icon, left + icon / 2, y, cell)
	RewardArt.words(parent, words, left + icon + gap, y, size, { align = "Left", color = color })
	return wide + icon + gap
end

return LeaderArt
