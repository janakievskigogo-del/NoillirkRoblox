--!strict
-- Location frames: every box, sign and button is framed in the material of the place the climber is in (forest wood,
-- village timber, mountain stone, aurora crystal, moon stone). Art is painted on a whole-pixel cell grid, merged
-- into as few plain Frames as possible and rebuilt only when a box changes size or the location changes.
-- Same drawing code and seeds as docs/gui_preview/src/art.js, the look the design was approved in.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type Options = {
	deco: number?, -- plates: 0 none, 1 left, 2 right, 3 right (moss) / left; boards: 0 none
	seed: number?,
	small: boolean?, -- boards: fewer ornaments
	keepRight: number?, -- boards: cells kept clear at the right end of the top beam
	awning: boolean?,
	critter: boolean?, -- the location's small animal sits on this plate
	outset: number?, -- px the art reaches past the box on every side
	fill: boolean?, -- false keeps the box's own colour
	cell: number?,
	theme: string?, -- pins one location
	edge: string?, -- wells: the thin bright line
	tone: string?, -- buttons: "dark" or "bright" face
	-- RankArt and StallArt
	rank: number?,
	thick: number?,
	plain: boolean?,
	goods: string?,
	shut: boolean?,
	picture: string?,
	flip: boolean?,
}
type Theme = {
	kind: string,
	K: string,
	hi: string,
	lt: string,
	md: string,
	dk: string,
	sh: string,
	bp: string,
	trim: { string },
	stud: { h: string, y: string, o: string },
	accent: string,
}
type Rect = { x: number, y: number, w: number, h: number, color: Color3, clear: number }
type Handle = {
	target: GuiObject,
	kind: string,
	opts: Options,
	holder: Frame,
	frames: { Frame },
	key: string,
	sign: string,
	fade: number,
	rects: { Rect },
	corner: UDim?,
	color: Color3,
	clear: number,
}

local M = 24 -- free cells around a piece for its ornaments
local NAVY, NAVY_LO, NAVY_HI = "#141e30", "#101827", "#1a2740"
local GOLD = { h = "#fff0a0", y = "#ffd24d", o = "#d48a1c" }
local THEMES: { [string]: Theme } = {
	forest = {
		kind = "wood",
		K = "#1c0e08",
		hi = "#e39c3c",
		lt = "#bd7029",
		md = "#8d4a1e",
		dk = "#643117",
		sh = "#42200f",
		bp = "#a35826",
		trim = { "#d58736", "#9b5726", "#733c1a" },
		stud = GOLD,
		accent = "#a6e05a",
	},
	village = {
		kind = "timber",
		K = "#2a160c",
		hi = "#ffdf97",
		lt = "#eab25a",
		md = "#c98336",
		dk = "#955824",
		sh = "#643717",
		bp = "#dc9a48",
		trim = { "#fff1d6", "#e2c79a", "#a9835a" },
		stud = { h = "#ffffff", y = "#f0d9b0", o = "#a9835a" },
		accent = "#ffc08a",
	},
	mountains = {
		kind = "stone",
		K = "#1b1e36",
		hi = "#dfe7fb",
		lt = "#a5b0d2",
		md = "#7f89ad",
		dk = "#5c6489",
		sh = "#3f4569",
		bp = "#939dc1",
		trim = { "#cfe9ff", "#8db4e2", "#4d6da6" },
		stud = { h = "#ffffff", y = "#a8e4ff", o = "#4f9fdc" },
		accent = "#a8e4ff",
	},
	aurora = {
		kind = "crystal",
		K = "#0a0e2c",
		hi = "#a9b8ff",
		lt = "#5a6cd6",
		md = "#36449c",
		dk = "#262f74",
		sh = "#191f52",
		bp = "#4354b4",
		trim = { "#7df5d6", "#3aa9a8", "#2a4f8c" },
		stud = { h = "#ffffff", y = "#7df5d6", o = "#2fa39c" },
		accent = "#7df5d6",
	},
	space = {
		kind = "moon",
		K = "#0c0c1e",
		hi = "#fbf7ff",
		lt = "#cfc8e6",
		md = "#a49cc6",
		dk = "#756e9c",
		sh = "#4d4775",
		bp = "#b8b0d8",
		trim = { "#ffe28a", "#e0a93c", "#8d5f1f" },
		stud = GOLD,
		accent = "#ffd97a",
	},
}
-- Where each look starts, in metres.
local PLACES: { { from: number, name: string } } = {
	{ from = 20000, name = "space" },
	{ from = 8000, name = "aurora" },
	{ from = 1000, name = "mountains" },
	{ from = 450, name = "village" },
}

local Skin = { current = "forest" }

function Skin.forAltitude(metres: number): string
	for _, place in PLACES do
		if metres >= place.from then
			return place.name
		end
	end
	return "forest"
end

-- ---- the canvas -------------------------------------------------------------------------------------------------
local p: { [number]: string } = {}
local W, H = 0, 0
local seed = 1
local floor, max, min = math.floor, math.max, math.min

local function begin(w: number, h: number)
	p, W, H = {}, w + 2 * M, h + 2 * M
end
local function rnd(): number
	seed = (seed * 16807) % 2147483647
	return seed / 2147483647
end
local function dice(n: number): number
	return floor(rnd() * n)
end
local function set(x: number, y: number, c: string)
	x += M
	y += M
	if x >= 0 and y >= 0 and x < W and y < H then
		p[y * W + x] = c
	end
end
local function rect(x: number, y: number, w: number, h: number, c: string)
	for j = 0, h - 1 do
		for i = 0, w - 1 do
			set(x + i, y + j, c)
		end
	end
end
-- Same box, but only its outer six cells: the middle of a frame is wiped anyway.
local function hollow(x: number, y: number, w: number, h: number, c: string?)
	for j = 0, h - 1 do
		local sides = j > 6 and j < h - 7 and w > 14
		local at = (y + M + j) * W + x + M
		for i = 0, w - 1 do
			if sides and i == 6 then
				break
			end
			p[at + i] = c :: any
			if sides then
				p[at + w - 1 - i] = c :: any
			end
		end
	end
end
local function wipe(x: number, y: number, w: number, h: number)
	hollow(x, y, w, h, nil)
end
-- A box with stepped corners; `c` may pick the colour per cell (nil leaves it open).
local function oct(
	x: number,
	y: number,
	w: number,
	h: number,
	k: number,
	c: string | ((number, number) -> string?)
)
	for j = 0, h - 1 do
		local d = max(0, k - min(j, h - 1 - j))
		local sides = j > 6 and j < h - 7 and w > 14
		for i = d, w - d - 1 do
			if sides and i > 6 and i < w - 7 then
				continue
			end
			local v = if type(c) == "function" then c(i, j) else c
			if v then
				set(x + i, y + j, v)
			end
		end
	end
end
local function sprite(rows: { string }, x: number, y: number, pal: { [string]: string }, flip: boolean?)
	local n = #rows[1]
	for j, row in rows do
		for i = 1, n do
			local c = pal[row:sub(i, i)]
			if c then
				set(x + (if flip then n - i else i - 1), y + j - 1, c)
			end
		end
	end
end
-- Soft shapes get a one-cell dark outline, never over the shape itself.
type Blob = { [number]: string }
local function key(x: number, y: number): number
	return (y + 512) * 2048 + x + 512
end
local function blob(map: Blob, line: string)
	for k in map do
		for _, step in { 1, -1, 2048, -2048 } do
			local at = k + step
			if not map[at] then
				set(at % 2048 - 512, at // 2048 - 512, line)
			end
		end
	end
	for k, c in map do
		set(k % 2048 - 512, k // 2048 - 512, c)
	end
end

local AURORA = { "#5ff0c0", "#4fe3d6", "#58c4f2", "#7f9dff", "#a884ff", "#d07af0" }
local function glow(t: number, x: number): string
	local v = (t % 1) * (#AURORA * 2 - 2)
	local k = if v > #AURORA - 1 then #AURORA * 2 - 2 - v else v
	local i = floor(k)
	return AURORA[min(#AURORA, (if k - i > (if x % 2 == 1 then 0.65 else 0.35) then i + 1 else i) + 1)]
end

-- ---- materials --------------------------------------------------------------------------------------------------
local function crater(x: number, y: number, r: number, T: Theme)
	if r < 2 then
		rect(x, y, 2, 1, T.sh)
		rect(x, y + 1, 2, 1, T.hi)
		return
	end
	rect(x + 1, y, r + 1, 1, T.sh)
	rect(x, y + 1, r + 3, 1, T.dk)
	set(x, y + 1, T.sh)
	rect(x + 1, y + 2, r + 1, 1, T.hi)
end

local function beam(x: number, y: number, w: number, h: number, T: Theme)
	local kind = T.kind
	oct(x, y, w, h, 1, T.K)
	local n = h - 2
	for j = 0, n - 1 do
		local c = if j == 0
			then T.hi
			elseif j == 1 and n > 3 then T.lt
			elseif j == n - 1 then T.sh
			elseif j == n - 2 and n > 4 then T.dk
			else T.md
		rect(x + 1, y + 1 + j, w - 2, 1, c)
	end
	if kind == "wood" or kind == "timber" then
		if n > 3 then
			local i = x + 3
			while i < x + w - 7 do
				local l = 3 + dice(6)
				local r = y + 3 + dice(max(1, n - 4))
				rect(i, r, min(l, x + w - 2 - i), 1, if rnd() < 0.55 then T.dk else T.bp)
				i += l + 2 + dice(6)
			end
		end
		local i = x + 15 + dice(8)
		while i < x + w - 9 do
			rect(i, y + 2, 1, n - 1, T.sh)
			i += 20 + dice(10)
		end
	elseif kind == "stone" then
		local i = x + 1
		while i < x + w - 1 do
			local l = 9 + dice(8)
			if x + w - 1 - i - l < 6 then
				l = x + w - 1 - i
			end
			rect(i, y + 1, 1, n, T.lt)
			if i + l < x + w - 1 then
				rect(i + l - 1, y + 1, 1, n, T.K)
			end
			rect(i + l - 2, y + 2, 1, n - 1, T.dk)
			if n > 3 then
				for _ = 0, math.ceil(l / 4) - 1 do
					local u, v = i + 2 + dice(max(1, l - 5)), y + 3 + dice(max(1, n - 4))
					set(u, v, if rnd() < 0.5 then T.bp else T.dk)
				end
			end
			i += l
		end
	elseif kind == "crystal" then
		local m = y + 1 + n // 2
		for i = 0, w - 7 do
			set(x + 3 + i, m, glow(i / 90, i))
		end
		if n > 4 then
			rect(x + 3, m + 1, w - 6, 1, T.sh)
		end
		local i = x + 9 + dice(8)
		while i < x + w - 6 do
			set(i, y + 2, "#ffffff")
			i += 16 + dice(14)
		end
	else
		local i = x + 5 + dice(8)
		while i < x + w - 8 do
			local v = y + 2 + dice(max(1, n - 4))
			crater(i, v, if n > 5 then 2 + dice(2) else 1, T)
			i += 13 + dice(14)
		end
	end
end

local function post(x: number, y: number, w: number, h: number, T: Theme, right: boolean, plain: boolean?)
	rect(x, y, w, h, T.K)
	local n = w - 2
	if T.kind == "timber" and not plain then
		-- Field-stone pillars, like the windmill's base.
		local S = if right then { "#c3c0b8", "#969289", "#716d68" } else { "#dedbd2", "#aaa69d", "#7d7973" }
		local j = y
		while j < y + h do
			local l = 4 + dice(3)
			if y + h - j - l < 3 then
				l = y + h - j
			end
			local split = if n > 4 and rnd() < 0.55 then 2 + dice(n - 4) else 0
			local function stone(u: number, v: number)
				rect(u, j, v, l - 1, S[2])
				rect(u, j, v, 1, S[1])
				rect(u, j + l - 2, v, 1, S[3])
			end
			if split > 0 then
				stone(x + 1, split)
				stone(x + 2 + split, n - split - 1)
			else
				stone(x + 1, n)
			end
			j += l
		end
		return
	end
	for i = 0, n - 1 do
		local c = if right
			then (if i == 0 then T.md elseif i == n - 1 then T.sh else T.dk)
			else (if i == 0 then T.lt elseif i == n - 1 then T.dk else T.md)
		rect(x + 1 + i, y, 1, h, c)
	end
	if T.kind == "wood" then
		local j = y + 6
		while j < y + h - 3 do
			rect(x + 1, j, n, 1, T.sh)
			rect(x + 2, j + 1, n - 1, 1, if right then T.md else T.bp)
			j += 8 + dice(6)
		end
	elseif T.kind == "stone" then
		local j = y + 5 + dice(4)
		while j < y + h - 3 do
			rect(x + 1, j, n, 1, T.K)
			rect(x + 1, j + 1, n, 1, if right then T.bp else T.hi)
			j += 8 + dice(5)
		end
	elseif T.kind == "crystal" then
		for j = 0, h - 5 do
			set(x + 1 + n // 2, y + 2 + j, glow(j / 70 + 0.3, j))
		end
	elseif T.kind == "moon" then
		local j = y + 5 + dice(5)
		while j < y + h - 6 do
			crater(x + 1, j, 1, T)
			j += 12 + dice(9)
		end
	end
end

-- ---- ornaments --------------------------------------------------------------------------------------------------
local MOSS = { "#d6ee3a", "#9fd021", "#6aa81a", "#3f7a14" }
local function moss(x: number, y: number, n: number, drip: number)
	local m: Blob = {}
	local u, d = 1, 1
	for i = 0, n - 1 do
		local e = min(i, n - 1 - i)
		u = min(e, 2, max(1, u + dice(3) - 1))
		d = min(e, max(0, if rnd() < 0.3 then 1 + dice(drip) else d - 1))
		local t, b = y - u, y + d
		for j = t, b do
			local f = (j - t) / (b - t + 1)
			local c = if j == t then 1 elseif f < 0.45 then 2 elseif f < 0.8 then 3 else 4
			if j == b and b > t then
				c = 4
			end
			m[key(x + i, j)] = MOSS[c]
		end
	end
	blob(m, "#14260d")
end
local function snow(x: number, y: number, n: number, thick: number, drip: number)
	local m: Blob = {}
	local u, d = 1, 0
	for i = 0, n - 1 do
		local e = min(i, n - 1 - i)
		if i % 3 == 0 then
			u = max(1, min(thick, u + dice(3) - 1))
		end
		if i % 2 == 0 then
			d = if rnd() < 0.35 then 1 + dice(drip) else max(0, d - 1)
		end
		local t, b = y - min(u, e), y + min(d, e)
		for j = t, b do
			m[key(x + i, j)] = if j == t then "#ffffff" elseif j == b and b > y then "#a9bdea" else "#e4eeff"
		end
	end
	blob(m, "#38446e")
end
local ICE = { "#f2fcff", "#aee2fb", "#6fb2e6" }
local function icicles(x: number, y: number, n: number, longest: number)
	local m: Blob = {}
	local i = 1
	while i < n - 3 do
		local l = 2 + dice(longest - 1)
		local w = if l > 3 then 3 else 2
		for j = 0, l - 1 do
			local k = if w == 3 then (if j < l / 2 then 3 else 1) else (if j < l - 1 then 2 else 1)
			local o = if w == 3 and k == 1 then 1 else 0
			for q = 0, k - 1 do
				m[key(x + i + o + q, y + j)] = ICE[q + 1]
			end
		end
		i += w + 1 + dice(5)
	end
	blob(m, "#2d4a7c")
end
local STRIPES = {
	{ "#e8503f", "#b83429", "#ff8a6c" },
	{ "#fff1d6", "#d9bd92", "#ffffff" },
	{ "#ef3a6b", "#b3234c", "#ff8fb0" },
}
local function awning(x: number, y: number, w: number, first: number, h: number)
	local dark = "#2a160c"
	local n = max(1, math.round(w / 7))
	rect(x - 1, y - 1, w + 2, h - 2, dark)
	for s = 0, n - 1 do
		local l, r = math.round(s * w / n), math.round((s + 1) * w / n)
		local c = STRIPES[if s % 2 == 1 then 2 else first]
		for i = l, r - 1 do
			local edge = min(i - l, r - 1 - i)
			local b = h - (if edge == 0 then 3 elseif edge == 1 then 2 else 1)
			for j = 0, b - 1 do
				set(x + i, y + j, if j == 0 then c[3] elseif j >= b - 2 then c[2] else c[1])
			end
			set(x + i, y + b, dark)
		end
		set(x + l, y + h - 3, dark)
	end
	rect(x - 1, y - 1, 1, h - 2, dark)
	rect(x + w, y - 1, 1, h - 2, dark)
end
local TEAL = { "#d8fff4", "#5ff0c8", "#2aa79c" }
local VIOLET = { "#f1dcff", "#b78bff", "#6f4cc4" }
local BLUE = { "#dff1ff", "#74b4ff", "#3a6bd0" }
local function shard(m: Blob, x: number, base: number, h: number, w: number, c: { string })
	for j = 0, h - 1 do
		local k = min(w, 1 + j)
		local o = (w - k) // 2
		for i = 0, k - 1 do
			m[key(x + o + i, base - h + j)] = if i < k / 3 then c[1] elseif i < k * 2 / 3 then c[2] else c[3]
		end
	end
end
local function crystals(x: number, base: number, flip: boolean)
	local m: Blob = {}
	if flip then
		shard(m, x, base, 5, 3, VIOLET)
		shard(m, x + 3, base, 9, 4, TEAL)
		shard(m, x + 7, base, 13, 5, BLUE)
	else
		shard(m, x, base, 13, 5, BLUE)
		shard(m, x + 5, base, 9, 4, TEAL)
		shard(m, x + 9, base, 5, 3, VIOLET)
	end
	blob(m, "#0a0e2c")
end
local SPACE_LINE = "#0c0c1e"
local function planet(x: number, y: number, r: number)
	local R = r + 5
	local back: Blob, ball: Blob, front: Blob = {}, {}, {}
	for q = 0, 719 do
		local t = q * math.pi / 360
		local i = floor(R * math.cos(t) + 0.5)
		local v = floor(y + 2.6 * math.sin(t) - i * 0.16 + 0.5)
		if math.sin(t) < 0 then
			back[key(x + i, v)] = "#e0a93c"
		else
			front[key(x + i, v)] = "#ffe28a"
		end
	end
	for j = -r, r do
		for i = -r, r do
			if i * i + j * j <= r * r + r * 0.6 then
				local l = (i + j) / r
				ball[key(x + i, y + j)] = if l < -0.55
					then "#efe6ff"
					elseif l < 0.35 then "#b9a7e6"
					else "#8672ba"
			end
		end
	end
	blob(back, SPACE_LINE)
	blob(ball, SPACE_LINE)
	blob(front, SPACE_LINE)
end
local function crescent(x: number, y: number, r: number)
	local m: Blob = {}
	for j = -r, r do
		for i = -r, r do
			if
				i * i + j * j <= r * r + r * 0.6 and (i - r * 0.55) ^ 2 + (j + r * 0.25) ^ 2 > (r * 0.85) ^ 2
			then
				m[key(x + i, y + j)] = if i + j < -r * 0.5
					then "#ffffff"
					elseif i < 0 then "#fff0c0"
					else "#ffd97a"
			end
		end
	end
	blob(m, SPACE_LINE)
end

local RIVET = { ".KKK.", "KhyyK", "KyyoK", "KyooK", ".KKK." }
local MUSHROOM = { K = "#1c0e08", r = "#f0402e", R = "#b8231f", w = "#fff3dc", c = "#f3e2c2", C = "#c39c74" }
local MUSHROOM_BIG = {
	"....KKKKK....",
	"..KKrwwrrKK..",
	".KrrwwrrrrrK.",
	".KrrrrrrwwrK.",
	"KrwwrrrrwwrRK",
	"KrwwrrrrrrRRK",
	"KRRRRRRRRRRRK",
	".KKKKKKKKKKK.",
	"....KcccCK...",
	"....KcccCK...",
	"....KcccCK...",
}
local MUSHROOM_SMALL = { ".KKKKK.", "KrwwrrK", "KrrrrwK", "KRRRRRK", ".KKKKK.", "..KcCK.", "..KcCK." }
local FLOWER = {
	p = "#ff7eb0",
	y = "#ffd24d",
	g = "#6fb52a",
	G = "#3f7a14",
	w = "#ffffff",
	b = "#7fa8ff",
}
local FLOWERS =
	{ "..p....w.....b..", ".pyp..wyw...byb.", "..pg...wg....bg.", ".g.g.g.g..g..g..", ".gGgGgGgGgGgGgG." }
local WHEAT =
	{ "..K..", ".KyK.", "KyyoK", "KyoyK", "KyyoK", "KyoyK", "KyyoK", ".KoK.", ".KoK.", ".KoK.", ".KoK." }
local SPARK = { "..K..", ".KyK.", "KywyK", ".KyK.", "..K.." }
local CRITTERS: { [string]: { rows: { string }, pal: { [string]: string } } } = {
	wood = {
		rows = {
			".K..K........",
			".K..K.KKKK...",
			".gKKgKooooK..",
			"KggggKoKKooK.",
			"KgKggKoKoKoK.",
			"KgggggKooKoK.",
			".KggggggKKKK.",
			"..KgggggggggK",
			"...KKKKKKKKK.",
		},
		pal = { K = "#1c0e08", g = "#f0c98a", o = "#c9683a" },
	},
	timber = {
		rows = {
			"...KKKK....",
			"..KbbbbK...",
			".KbwKbbK...",
			"ooKbbbbbK..",
			".KrrbbbbbKK",
			".KrrrbBBbbK",
			".KrrrbBBBK.",
			"..KrrrbbK..",
			"...KKKKK...",
			"....o.o....",
		},
		pal = { K = "#2a160c", b = "#7a8fc0", B = "#4d6097", w = "#ffffff", r = "#f0744a", o = "#f2a33a" },
	},
	stone = {
		rows = {
			".KK..KK.....",
			"KwwKKwwK....",
			"KwpKKwpK....",
			"KwpKKwpK....",
			".KwwwwwK....",
			"KwKwwKwwKKK.",
			"KwwppwwwwwwK",
			"KwwwwwwwwwwK",
			".KwwwwwwwKWK",
			".KwwKwwwKwwK",
			"..KKKKKKKKK.",
		},
		pal = { K = "#38446e", w = "#ffffff", W = "#e4eeff", p = "#ff9bb5" },
	},
	crystal = {
		rows = {
			".....K.....",
			"....KyK....",
			"....KyK....",
			"KKKKyyyKKKK",
			"KywyyyyyyyK",
			".KyyKyKyyK.",
			"..KyyyyyK..",
			"..KyyyyyK..",
			".KyyKKKyyK.",
			".KyK...KyK.",
			"..K.....K..",
		},
		pal = { K = "#0a0e2c", y = "#ffe680", w = "#ffffff" },
	},
	moon = {
		rows = {
			"......KKK......",
			"......KrK......",
			"KKKKK.KsK.KKKKK",
			"KbBbKKsssKKbBbK",
			"KBbBKssssSKBbBK",
			"KbBbKsgggSKbBbK",
			"KKKKKsssSSKKKKK",
			".....KKKKK.....",
			"......KhK......",
			"......KKK......",
		},
		pal = {
			K = "#0c0c1e",
			s = "#e9e4f8",
			S = "#a49cc6",
			b = "#58a4ff",
			B = "#2f62c8",
			g = "#ffd24d",
			r = "#ff5a5a",
			h = "#a49cc6",
		},
	},
}
local function rivet(x: number, y: number, T: Theme)
	sprite(RIVET, x, y, { K = T.K, h = T.stud.h, y = T.stud.y, o = T.stud.o })
end

-- ---- pieces -----------------------------------------------------------------------------------------------------
-- The carved two-cell rim shared by plates and buttons. The middle stays open: the box behind shows through.
local function rim(T: Theme, w: number, h: number, more: number)
	seed = 11 + w * 31 + h * 7 + more
	oct(0, 0, w, h, 2, T.K)
	oct(1, 1, w - 2, h - 2, 2, function(i, j)
		return if j == 0
			then T.hi
			elseif j == 1 then T.lt
			elseif j == h - 3 then T.sh
			elseif j == h - 4 then T.dk
			elseif i < 3 then T.lt
			elseif i >= w - 5 then T.dk
			else T.md
	end)
	if T.kind == "stone" then
		local i = 8 + dice(5)
		while i < w - 6 do
			rect(i, 1, 1, 2, T.K)
			rect(i - 3, h - 3, 1, 2, T.K)
			i += 9 + dice(6)
		end
		for j = 7, h - 6, 7 do
			rect(1, j, 2, 1, T.K)
			rect(w - 3, j + 2, 2, 1, T.K)
		end
	elseif T.kind == "wood" or T.kind == "timber" then
		local i = 7 + dice(6)
		while i < w - 7 do
			rect(i, 2, 3, 1, T.dk)
			rect(i - 2, h - 3, 3, 1, T.bp)
			i += 8 + dice(7)
		end
	elseif T.kind == "crystal" then
		for i = 0, w - 9 do
			set(4 + i, 2, glow(i / 60, i))
			set(4 + i, h - 3, glow(i / 60 + 0.4, i))
		end
	else
		local i = 6 + dice(6)
		while i < w - 7 do
			rect(i, 2, 2, 1, T.sh)
			rect(i + 4, h - 3, 2, 1, T.sh)
			i += 12 + dice(8)
		end
	end
	oct(3, 3, w - 6, h - 6, 1, T.K)
	wipe(4, 5, w - 8, h - 10)
	wipe(5, 4, w - 10, h - 8)
end

local function plate(T: Theme, w: number, h: number, o: Options)
	rim(T, w, h, o.seed or 0)
	rect(5, 4, w - 10, 1, NAVY_LO)
	rect(4, h - 6, w - 8, 1, NAVY_HI)
	rect(5, h - 5, w - 10, 1, NAVY_HI)
	local v = o.deco or 1
	if v ~= 0 then
		local n = max(8, min(18, floor(w * 0.36)))
		if T.kind == "wood" then
			moss(if v == 1 then 1 elseif v == 2 then w - n - 2 else w - n - 1, 1, n, 3)
		elseif T.kind == "timber" then
			local cut = if w > 40 then 16 elseif w > 24 then 9 else 5
			local rows = {}
			for i, row in FLOWERS do
				rows[i] = row:sub(1, cut)
			end
			sprite(rows, if v == 2 then w - cut - 2 else 2, -4, FLOWER)
		elseif T.kind == "stone" then
			snow(1, 0, w - 2, 2, 2)
			icicles(if v == 2 then w - n - 2 else 2, h, n, 4)
		elseif T.kind == "crystal" then
			local m: Blob = {}
			local x = if v == 2 then w - 9 else 1
			shard(m, x, 2, 6, 3, if v == 2 then VIOLET else TEAL)
			shard(m, x + 4, 2, 4, 3, if v == 2 then TEAL else BLUE)
			blob(m, T.K)
			set(x + 3, 2, T.K)
		else
			sprite(SPARK, if v == 2 then w - 4 else -1, -1, { K = T.K, y = "#ffd24d", w = "#ffffff" })
		end
	end
	if o.critter then
		local pet = CRITTERS[T.kind]
		sprite(pet.rows, w - 21, 1 - #pet.rows, pet.pal)
	end
end

-- A framed face in the box's own colour, lit along the top and shaded along the foot.
local function framed(T: Theme, w: number, h: number, o: Options)
	rim(T, w, h, o.seed or 0)
	local n = h - 8
	rect(5, 4, w - 10, 1, "#ffffff@0.5")
	for j = 1, floor(n * 0.3) do
		rect(4, 4 + j, w - 8, 1, "#ffffff@0.87")
	end
	for j = math.ceil(n * 0.66), n - 2 do
		rect(4, 4 + j, w - 8, 1, "#000000@0.9")
	end
	rect(5, h - 5, w - 10, 1, "#000000@0.5")
end

-- Every button: the box's own colour in one dark line, one lit row on top and two shaded rows at the foot. No grain.
local function button(_T: Theme, w: number, h: number, o: Options)
	oct(0, 0, w, h, 2, "#0b1120")
	wipe(1, 2, w - 2, h - 4)
	wipe(2, 1, w - 4, h - 2)
	rect(2, 1, w - 4, 1, if o.tone == "bright" then "#ffffff@0.52" else "#ffffff@0.9")
	rect(1, h - 3, w - 2, 1, "#000000@0.73")
	rect(2, h - 2, w - 4, 1, "#000000@0.73")
end

local function well(T: Theme, w: number, h: number, o: Options)
	oct(0, 0, w, h, 1, T.K)
	oct(1, 1, w - 2, h - 2, 1, function(_, j)
		-- A bright line runs all the way round; the plain one is shaded on top.
		return o.edge or (if j == 0 then T.sh else T.trim[2])
	end)
	wipe(2, 3, w - 4, h - 6)
	wipe(3, 2, w - 6, h - 4)
	rect(3, 2, w - 6, 1, "#060a12")
end

local function board(T: Theme, w: number, h: number, o: Options)
	seed = 97 + w * 13 + h * 5 + (o.seed or 0)
	local s, R = o.small, o.keepRight
	post(2, 6, 7, h - 12, T, false)
	post(w - 9, 6, 7, h - 12, T, true)
	local x, y = 8, 7
	local BW, BH = w - 16, h - 14
	hollow(x, y, BW, BH, T.K)
	hollow(x + 1, y, BW - 2, BH, T.trim[1])
	hollow(x + 2, y, BW - 4, BH, T.trim[2])
	rect(x + 1, y + BH - 3, BW - 2, 2, T.trim[3])
	oct(x + 3, y + 1, BW - 6, BH - 4, 1, T.K)
	wipe(x + 4, y + 3, BW - 8, BH - 8)
	wipe(x + 5, y + 2, BW - 10, BH - 6)
	rect(x + 5, y + 2, BW - 10, 1, NAVY_LO)
	rect(x + 4, y + BH - 6, BW - 8, 1, NAVY_HI)
	rect(x + 5, y + BH - 5, BW - 10, 1, NAVY_HI)
	beam(0, h - 8, w, 8, T)
	beam(0, 0, w, 8, T)
	local bare = o.deco == 0
	local covered = T.kind == "timber" and o.awning ~= false and not bare
	for _, u in { 3, w - 8 } do
		if not covered or (R and u > 3) then
			rivet(u, 2, T)
		end
		rivet(u, h - 7, T)
	end
	if bare then
		return
	end
	if T.kind == "wood" then
		local n = if s then 20 else 26
		moss(12, 1, n, 5)
		if not R then
			moss(w - n - 14, 1, n, 5)
		end
		moss(24, h - 7, 14, 4)
		moss(w - 40, h - 7, 14, 4)
		sprite(MUSHROOM_BIG, -4, h - 16, MUSHROOM)
		sprite(MUSHROOM_SMALL, 9, h - 14, MUSHROOM)
		sprite(MUSHROOM_BIG, w - 9, h - 16, MUSHROOM, true)
	elseif T.kind == "timber" then
		if o.awning ~= false then
			awning(4, -2, if R then w - 8 - R else w - 8, 1, 8)
		end
		sprite(FLOWERS, 10, h - 11, FLOWER)
		sprite(FLOWERS, w - 26, h - 11, FLOWER, true)
		local pal = { y = "#ffd24d", o = "#c98a22", K = T.K }
		for _, at in { { -1, -3 }, { -4, 0 }, { w - 4, -3 }, { w - 1, 0 } } do
			sprite(WHEAT, at[1], h - 11 + at[2], pal)
		end
	elseif T.kind == "stone" then
		snow(0, 0, if R then w - R else w, 4, 3)
		rivet(3, 3, T)
		rivet(w - 8, 3, T)
		snow(8, h - 8, if s then 34 else 46, 2, 2)
		snow(w - (if s then 38 else 52), h - 8, if s then 30 else 44, 2, 2)
		icicles(4, h, floor(w * 0.3), 8)
		icicles(floor(w * 0.66), h, floor(w * 0.3), 8)
	elseif T.kind == "crystal" then
		if not s then
			crystals(10, 2, false)
		end
		if not R then
			crystals(w - 23, 2, true)
		end
		local m: Blob = {}
		shard(m, -2, h - 6, 9, 4, VIOLET)
		shard(m, 3, h - 6, 5, 3, TEAL)
		shard(m, w - 2, h - 6, 9, 4, TEAL)
		shard(m, w - 6, h - 6, 5, 3, BLUE)
		blob(m, T.K)
	else
		if not s then
			crescent(21, -3, 8)
		end
		if not R then
			rect(w - 22, -9, 3, 10, T.K)
			rect(w - 21, -8, 1, 9, T.lt)
			rect(w - 26, -5, 11, 3, T.K)
			rect(w - 25, -4, 9, 1, T.hi)
			sprite(
				{ ".KKK.", "KrrRK", "KrRRK", ".KKK." },
				w - 23,
				-12,
				{ K = T.K, r = "#ff8a7a", R = "#e0433c" }
			)
		end
		planet(w - 1, h - 6, if s then 5 else 6)
	end
end

local ROPE = { "#24140b", "#5e3716", "#a86c2b", "#cf9545" }
local function hanger(T: Theme, _w: number, n: number)
	for j = 0, n - 1 do
		if T.kind == "wood" or T.kind == "timber" then
			for i = 0, 4 do
				local s = (i + j) % 4
				set(i, j, ROPE[if i == 0 or i == 4 then 1 elseif s == 0 then 2 elseif s < 3 then 3 else 4])
			end
		elseif T.kind == "stone" then
			local k = j % 6
			if k < 4 then
				rect(0, j, 5, 1, T.K)
				rect(1, j, 3, 1, if k == 0 then T.hi else T.md)
				if k == 1 or k == 2 then
					set(2, j, T.K)
				end
			else
				rect(1, j, 3, 1, T.K)
				set(2, j, T.lt)
			end
		elseif T.kind == "crystal" then
			local bead = j % 7 == 3
			rect(if bead then 0 else 1, j, if bead then 5 else 3, 1, T.K)
			if bead then
				rect(1, j, 3, 1, "#d9fff4")
			else
				set(2, j, glow(j / 40, j))
			end
		else
			rect(0, j, 5, 1, T.K)
			set(1, j, if j % 5 == 2 then T.trim[2] else T.hi)
			set(2, j, if j % 5 == 2 then T.trim[2] else T.md)
			set(3, j, if j % 5 == 2 then T.trim[2] else T.sh)
		end
	end
end

-- The altitude ruler as a climbing pole.
local function pole(T: Theme, _w: number, n: number)
	seed = 5 + n
	if T.kind == "stone" then
		rect(0, 0, 5, n, T.K)
		for i = 1, 3 do
			rect(i, 0, 1, n, ICE[i])
		end
		for j = 6, n - 1, 13 do
			rect(1, j, 3, 1, "#4f83bf")
		end
	else
		post(0, 0, 5, n, T, false, true)
	end
	if T.kind == "wood" then
		for j = 2, n - 7 do
			if math.cos(j / 5) > -0.2 then
				set(floor(2.5 + 1.4 * math.sin(j / 5)), j, if j % 4 == 0 then "#b6e02e" else "#5f9a1c")
			end
		end
	elseif T.kind == "timber" then
		for j = 0, n - 1 do
			if j % 12 < 5 then
				set(1, j, "#ff8a6c")
				rect(2, j, 2, 1, "#e8503f")
			end
		end
	end
	rect(-1, 0, 7, 2, T.K)
	rect(-1, n - 2, 7, 2, T.K)
	rect(0, 0, 5, 1, T.hi)
	rect(0, n - 2, 5, 1, T.md)
end

-- The gold rim and navy face of the round timer; Timer lights the ring in between.
local function dial(T: Theme)
	for j = 0, 20 do
		for i = 0, 20 do
			local u, v = i - 10, j - 10
			local r = math.sqrt(u * u + v * v)
			if r <= 10.4 then
				set(
					i,
					j,
					if r > 9.3
						then T.K
						elseif r > 8.3 then (if u + v < 0 then T.hi else T.md)
						elseif r > 7.5 then T.K
						elseif r > 5.3 then "#33405a"
						elseif r > 4.6 then T.K
						else NAVY
				)
			end
		end
	end
end

local function stall(_T: Theme, w: number)
	awning(0, 0, w, 3, 9)
end

local PAINT: { [string]: (Theme, number, number, Options) -> () } = {
	plate = plate,
	button = button,
	rim = framed,
	well = well,
	board = board,
	hanger = hanger :: any,
	pole = pole :: any,
	dial = dial :: any,
	stall = stall :: any,
}
-- Cells each piece reaches past its box, and the fewest cells it can be drawn in.
local REACH: { [string]: number } =
	{ plate = 1, button = 1, rim = 1, well = 0, board = 8, hanger = 0, pole = 0, dial = 0, stall = 0 }
local LEAST: { [string]: number } =
	{ plate = 14, button = 8, rim = 12, well = 6, board = 60, hanger = 1, pole = 8, dial = 1, stall = 14 }
local LOWEST: { [string]: number } =
	{ plate = 11, button = 8, rim = 11, well = 6, board = 34, hanger = 1, pole = 8, dial = 1, stall = 9 }
local FILL: { [string]: string? } = { plate = NAVY, board = NAVY, well = "#0b111d" }

-- ---- cells to rectangles ----------------------------------------------------------------------------------------
local colours: { [string]: { color: Color3, clear: number } } = {}
local function colour(code: string)
	local known = colours[code]
	if not known then
		local at = code:find("@", 1, true)
		known = {
			color = Color3.fromHex(if at then code:sub(1, at - 1) else code),
			clear = if at then tonumber(code:sub(at + 1)) :: number else 0,
		}
		colours[code] = known
	end
	return known
end
-- Long strips first with the marks on them laid on top, and equal strips in neighbouring rows joined: far fewer
-- Frames than one per run. A strip only grows down while everything under it in the new row was drawn before it.
type Strip = { rect: Rect, order: number }
local function merge(): { Rect }
	local rects: { Rect } = {}
	local above: { [string]: Strip } = {}
	for y = 0, H - 1 do
		local row: { [string]: Strip } = {}
		local base = y * W
		local function emit(x0: number, x1: number, code: string, under: number): number
			local id = `{x0}:{x1}:{code}`
			local up = above[id]
			if up and up.order > under then
				up.rect.h += 1
				row[id] = up
				return up.order
			end
			local c = colour(code)
			local r = { x = x0 - M, y = y - M, w = x1 - x0, h = 1, color = c.color, clear = c.clear }
			table.insert(rects, r)
			row[id] = { rect = r, order = #rects }
			return #rects
		end
		local function span(x0: number, x1: number, under: number)
			while x0 < x1 do
				local code = p[base + x0]
				local last = x1 - 1
				while p[base + last] ~= code do
					last -= 1
				end
				local order = emit(x0, last + 1, code, under)
				local i = x0
				while i <= last do
					if p[base + i] == code then
						i += 1
					else
						local e = i
						while p[base + e] ~= code do
							e += 1
						end
						span(i, e, order)
						i = e
					end
				end
				x0 = last + 1
			end
		end
		local x = 0
		while x < W do
			local code = p[base + x]
			if not code then
				x += 1
				continue
			end
			local e = x + 1
			if colour(code).clear > 0 then
				while p[base + e] == code do
					e += 1
				end
				emit(x, e, code, 0)
			else
				while e < W and p[base + e] and colour(p[base + e]).clear == 0 do
					e += 1
				end
				span(x, e, 0)
			end
			x = e
		end
		above = row
	end
	return rects
end

-- Everything about a piece that changes its picture, besides its size and location.
local function signature(kind: string, o: Options): string
	return table.concat({
		kind,
		tostring(o.deco),
		tostring(o.seed),
		tostring(o.small),
		tostring(o.keepRight),
		tostring(o.awning),
		tostring(o.critter),
		tostring(o.edge),
		tostring(o.tone),
		tostring(o.outset),
		tostring(o.cell),
		tostring(o.theme),
		tostring(o.rank),
		tostring(o.thick),
		tostring(o.plain),
		tostring(o.goods),
		tostring(o.shut),
		tostring(o.picture),
		tostring(o.flip),
	}, "|")
end

local cache: { [string]: { Rect } } = {}
local cached = 0
local function art(kind: string, name: string, w: number, h: number, o: Options): { Rect }
	local id = `{signature(kind, o)}|{name}|{w}|{h}`
	local known = cache[id]
	if not known then
		begin(w, h)
		PAINT[kind](THEMES[name], w, h, o)
		known = merge()
		if cached >= 200 then
			cache, cached = {}, 0
		end
		cache[id] = known
		cached += 1
	end
	return known
end
Skin.art = art

-- For art kept in other modules (RankArt, StallArt): the same canvas and materials, under a new kind of piece.
-- `size` pins a piece to a number of cells, such as a small picture.
Skin.kit = {
	themes = THEMES,
	seed = function(value: number)
		seed = value
	end,
	dice = dice,
	set = set,
	rect = rect,
	oct = oct,
	sprite = sprite,
	key = key,
	blob = blob,
	beam = beam,
	post = post,
	moss = moss,
	mushroom = function(x: number, y: number, flip: boolean?)
		sprite(MUSHROOM_BIG, x, y, MUSHROOM, flip)
	end,
}
local FIXED: { [string]: (Options) -> (number, number) } = {}
function Skin.register(
	kind: string,
	paint: (Theme, number, number, Options) -> (),
	size: ((Options) -> (number, number))?
)
	PAINT[kind], REACH[kind], LEAST[kind], LOWEST[kind] = paint, 0, 1, 1
	FIXED[kind] = size :: any
end

-- ---- dressing live boxes ----------------------------------------------------------------------------------------
local handles: { [GuiObject]: Handle } = {}
local dirty: { [Handle]: boolean } = {}
local queue: { Handle } = {}

-- Art px per cell: 3 on monitors and tablets, 2 on phones.
function Skin.cell(): number
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return if view.X >= 900 and view.Y >= 560 then 3 else 2
end

local function mark(handle: Handle)
	if not dirty[handle] then
		dirty[handle] = true
		table.insert(queue, handle)
	end
end

-- A box's size in its own units: scaled ancestors shrink AbsoluteSize, never the art's cells.
local function localSize(target: GuiObject): (number, number)
	local scale = 1
	local node: Instance? = target
	while node and node:IsA("GuiObject") do
		local zoom = node:FindFirstChildOfClass("UIScale")
		if zoom then
			scale *= zoom.Scale
		end
		node = node.Parent
	end
	if scale < 0.01 then
		return 0, 0
	end
	return target.AbsoluteSize.X / scale, target.AbsoluteSize.Y / scale
end

local function shown(target: GuiObject): boolean
	local node: Instance? = target
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

local THIN = { hanger = true, pole = true }
local function build(handle: Handle)
	local target, kind, opts = handle.target, handle.kind, handle.opts
	local width, height = localSize(target)
	if width < 1 or height < 1 then
		return
	end
	local cell = opts.cell or Skin.cell()
	local reach = opts.outset or REACH[kind] * cell
	local w = max(LEAST[kind], math.round((width + 2 * reach) / cell))
	local h = max(LOWEST[kind], math.round((height + 2 * reach) / cell))
	if kind == "button" then
		-- Never wider than its box: the thin line covers what is left over, so no gap shows between them.
		w, h = max(8, floor(width / cell) + 2), max(8, floor(height / cell) + 2)
		-- Rounded enough that no colour peeks out of the cut corners.
		local corner = target:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0, 2 * cell)
		end
	end
	if THIN[kind] then
		w = 5
	elseif kind == "dial" then
		w, h = 21, 21
	elseif kind == "stall" then
		h = 9
	elseif FIXED[kind] then
		w, h = FIXED[kind](opts)
	end
	local pad = target:FindFirstChildOfClass("UIPadding")
	local dx = if pad then pad.PaddingLeft.Offset else 0
	local dy = if pad then pad.PaddingTop.Offset else 0
	handle.holder.Position = UDim2.fromOffset(
		floor((width - w * cell) / 2 + 0.5) - dx,
		(if THIN[kind] or kind == "stall" then 0 else floor((height - h * cell) / 2 + 0.5)) - dy
	)
	local name = opts.theme or Skin.current
	local id = `{handle.sign}|{name}|{w}|{h}|{cell}`
	if id == handle.key then
		return
	end
	handle.key = id
	local rects = art(kind, name, w, h, opts)
	handle.rects = rects
	local frames = handle.frames
	for i, r in rects do
		local frame = frames[i]
		if not frame then
			frame = Instance.new("Frame")
			frame.BorderSizePixel = 0
			frame.Name = "Px"
			frames[i] = frame
		end
		frame.Position = UDim2.fromOffset(r.x * cell, r.y * cell)
		frame.Size = UDim2.fromOffset(r.w * cell, r.h * cell)
		frame.BackgroundColor3 = r.color
		frame.BackgroundTransparency = r.clear + (1 - r.clear) * handle.fade
		if not frame.Parent then
			frame.Parent = handle.holder
		end
	end
	for i = #frames, #rects + 1, -1 do
		frames[i]:Destroy()
		frames[i] = nil
	end
end

-- New boxes get their frame at once; a change of location recolours the screen as a quick wave.
local running = false
local NEW_BUDGET, WAVE_BUDGET = 0.012, 0.004
local function run()
	if running then
		return
	end
	running = true
	RunService.RenderStepped:Connect(function()
		if #queue == 0 then
			return
		end
		local started = os.clock()
		local later: { Handle } = {}
		for _, handle in queue do
			if not dirty[handle] then
				continue
			end
			local budget = if handle.key == "" then NEW_BUDGET else WAVE_BUDGET
			if os.clock() - started > budget or not shown(handle.target) then
				table.insert(later, handle)
				continue
			end
			dirty[handle] = nil
			build(handle)
		end
		queue = later
	end)
end

-- Frames `target` as `kind`. Calling it again changes the piece; nil removes the art and restores the plain box.
function Skin.dress(target: GuiObject, kind: string?, options: Options?)
	local handle = handles[target]
	local stroke = target:FindFirstChildOfClass("UIStroke")
	local corner = target:FindFirstChildOfClass("UICorner")
	if not kind then
		if handle then
			dirty[handle] = nil
			handles[target] = nil
			handle.holder:Destroy()
			if stroke then
				stroke.Enabled = true
			end
			if corner and handle.corner then
				corner.CornerRadius = handle.corner
			end
			if handle.opts.fill ~= false and FILL[handle.kind] then
				target.BackgroundColor3, target.BackgroundTransparency = handle.color, handle.clear
			end
		end
		return
	end
	local opts: Options = options or {}
	local sign = signature(kind, opts)
	if handle then
		if handle.sign ~= sign then
			handle.kind, handle.opts, handle.sign = kind, opts, sign
			mark(handle)
		end
	else
		local holder = Instance.new("Frame")
		holder.Name = "LocationFrame"
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		holder.Size = UDim2.fromOffset(1, 1)
		-- Under everything the box holds.
		holder.ZIndex = -5
		holder.Interactable = false
		holder.Parent = target
		local made: Handle = {
			target = target,
			kind = kind,
			opts = opts,
			sign = sign,
			holder = holder,
			frames = {},
			key = "",
			fade = 0,
			rects = {},
			corner = if corner then corner.CornerRadius else nil,
			color = target.BackgroundColor3,
			clear = target.BackgroundTransparency,
		}
		handle = made
		handles[target] = made
		target:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if handles[target] == made then
				mark(made)
			end
		end)
		target.Destroying:Once(function()
			dirty[made] = nil
			if handles[target] == made then
				handles[target] = nil
			end
		end)
		mark(made)
		run()
	end
	if stroke then
		stroke.Enabled = false
	end
	if corner then
		corner.CornerRadius = UDim.new(0, if kind == "well" then 0 else 4)
	end
	local fill = FILL[kind]
	if fill and opts.fill ~= false then
		target.BackgroundColor3 = Color3.fromHex(fill)
		target.BackgroundTransparency = 0
	end
end

-- Moves a button's frame onto its painted face (Screen.slim).
function Skin.move(from: GuiObject, to: GuiObject)
	local handle = handles[from]
	if handle then
		local kind, opts = handle.kind, handle.opts
		Skin.dress(from, nil)
		Skin.dress(to, kind, opts)
	end
end

-- 0 = solid, 1 = gone. Only the ruler fades its art.
function Skin.fade(target: GuiObject, amount: number)
	local handle = handles[target]
	if handle and handle.fade ~= amount then
		handle.fade = amount
		for i, r in handle.rects do
			local frame = handle.frames[i]
			if frame then
				frame.BackgroundTransparency = r.clear + (1 - r.clear) * amount
			end
		end
	end
end

local listeners: { [Instance]: () -> () } = {}
-- Runs `paint` now and whenever the location changes, for text and marks in its colours.
function Skin.follow(owner: Instance, paint: () -> ())
	listeners[owner] = paint
	owner.Destroying:Once(function()
		listeners[owner] = nil
	end)
	paint()
end

function Skin.accent(): Color3
	return Color3.fromHex(THEMES[Skin.current].accent)
end

-- The location's metal: rivets and big ruler rungs, then its plain material.
function Skin.metal(): (Color3, Color3, Color3)
	local T = THEMES[Skin.current]
	return Color3.fromHex(T.stud.y), Color3.fromHex(T.lt), Color3.fromHex(T.K)
end

function Skin.set(name: string)
	if name == Skin.current then
		return
	end
	Skin.current = name
	for _, handle in handles do
		if not handle.opts.theme then
			mark(handle)
		end
	end
	for _, paint in listeners do
		paint()
	end
end

-- The screen changed size class (a rotated phone): every piece redraws at the new cell size.
function Skin.refresh()
	for _, handle in handles do
		mark(handle)
	end
end

function Skin.stats(): (number, number, number)
	local boxes, frames = 0, 0
	for _, handle in handles do
		boxes += 1
		frames += #handle.frames
	end
	return boxes, frames, #queue
end

return Skin
