--!strict
-- The pictures of the emotes. Everything is drawn on a grid of cells, one cell being two of the pets' units, and kept
-- as one gradient strip per row (EmotePen shows them).

export type Layer = { color: ColorSequence, clear: NumberSequence }
export type Picture = { w: number, h: number, rows: { { Layer } } }

type Shade = (nx: number, ny: number, x: number, y: number) -> string?
type Fill = string | Shade
type Grid = { w: number, h: number, d: { [number]: string } }

local EmoteArt = {}

local INK = "#1b1726"
local RED = { "#7d1420", "#b81f2c", "#e63a3a", "#ff6f5e", "#ffc2b0" }
local PINK = { "#a53a72", "#dc5b93", "#ff8fb8", "#ffbdd5", "#ffe6ef" }
local GOLD = { "#8a5310", "#c98f1c", "#ffc93f", "#ffe28a", "#fff6cf" }
local BROWN = { "#4a1f0c", "#7a3714", "#a8551f", "#d07f35", "#efb068" }
local DUCK = { "#c98f1c", "#e8ac1c", "#ffd23f", "#ffe680", "#fff6cf" }
local CURLS = { "#e63a3a", "#ff9a2a", "#ffd93f", "#4fc45a", "#3fa4f0", "#a463e8" }

local tints: { [string]: Color3 } = {}
local function tint(hex: string): Color3
	local known = tints[hex]
	if not known then
		known = Color3.fromHex(hex)
		tints[hex] = known
	end
	return known
end
EmoteArt.tint = tint

local function mix(a: string, b: string, share: number): string
	return "#" .. tint(a):Lerp(tint(b), share):ToHex()
end
-- The same "random" number for the same cell every time.
local function chance(a: number, b: number): number
	local n = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return n - math.floor(n)
end
EmoteArt.chance = chance

---- drawing on a grid ----
local function set(g: Grid, x: number, y: number, ink: string?)
	x, y = math.floor(x), math.floor(y)
	if ink and x >= 0 and y >= 0 and x < g.w and y < g.h then
		g.d[y * g.w + x] = ink
	end
end
local function rect(g: Grid, x: number, y: number, w: number, h: number, ink: string)
	for j = 0, h - 1 do
		for i = 0, w - 1 do
			set(g, x + i, y + j, ink)
		end
	end
end
local function ell(g: Grid, cx: number, cy: number, rx: number, ry: number, fill: Fill)
	for y = math.floor(cy - ry - 1), cy + ry + 1 do
		for x = math.floor(cx - rx - 1), cx + rx + 1 do
			local nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1 then
				set(g, x, y, if type(fill) == "string" then fill else fill(nx, ny, x, y))
			end
		end
	end
end
local function stamp(g: Grid, x: number, y: number, rows: { string }, inks: { [string]: string })
	for j, row in rows do
		for i = 1, #row do
			set(g, x + i - 1, y + j - 1, inks[row:sub(i, i)])
		end
	end
end
-- A dark line around whatever is drawn so far.
local function outline(g: Grid, ink: string?)
	local drawn = table.clone(g.d)
	for y = 0, g.h - 1 do
		for x = 0, g.w - 1 do
			local at = y * g.w + x
			if
				not drawn[at]
				and (
					(x > 0 and drawn[at - 1])
					or (x < g.w - 1 and drawn[at + 1])
					or drawn[at - g.w]
					or drawn[at + g.w]
				)
			then
				g.d[at] = ink or INK
			end
		end
	end
end
-- Light from the upper left: 1 darkest to 5 lightest.
local function lit(nx: number, ny: number): number
	local light = -0.48 * nx - 0.58 * ny + 0.66 * math.sqrt(math.max(0, 1 - nx * nx - ny * ny))
	return if light < 0.08
		then 1
		elseif light < 0.42 then 2
		elseif light < 0.82 then 3
		elseif light < 0.955 then 4
		else 5
end
local function ball(inks: { string }): Shade
	return function(nx, ny)
		return inks[lit(nx, ny)]
	end
end

local DIGITS = {
	"111101101101111",
	"010110010010111",
	"111001111100111",
	"111001111001111",
	"101101111001001",
	"111100111001111",
	"111100111101111",
	"111001001010010",
	"111101111101111",
	"111101111001111",
}
local function digits(g: Grid, text: string, x: number, y: number, zoom: number, ink: string)
	for n = 1, #text do
		local map = DIGITS[tonumber(text:sub(n, n)) :: number + 1]
		for i = 0, 14 do
			if map:sub(i + 1, i + 1) == "1" then
				rect(g, x + i % 3 * zoom, y + i // 3 * zoom, zoom, zoom, ink)
			end
		end
		x += 4 * zoom
	end
end
local LETTERS: { [string]: { string } } = {
	G = { "01110", "10000", "10111", "10001", "01110" },
	H = { "10001", "10001", "11111", "10001", "10001" },
	A = { "01110", "10001", "11111", "10001", "10001" },
	N = { "10001", "11001", "10101", "10011", "10001" },
	I = { "111", "010", "010", "010", "111" },
	C = { "01111", "10000", "10000", "10000", "01111" },
	E = { "11111", "10000", "11110", "10000", "11111" },
	O = { "01110", "10001", "10001", "10001", "01110" },
	P = { "11110", "10001", "11110", "10000", "10000" },
	S = { "01111", "10000", "01110", "00001", "11110" },
}
local function wide(word: string): number
	local n = -1
	for i = 1, #word do
		n += #LETTERS[word:sub(i, i)][1] + 1
	end
	return n
end

---- a grid turned into strips ----
-- A gradient holds 20 keys: a row busier than this takes another strip on top.
local MOST_KEYS = 18
local function layers(g: Grid, y: number, flip: boolean): { Layer }
	local w = g.w
	local list: { Layer } = {}
	local colors: { ColorSequenceKeypoint }, clears: { NumberSequenceKeypoint } =
		{}, { NumberSequenceKeypoint.new(0, 1) }
	local ink: string?, clear = nil, 1
	local function close(at: number)
		if ink then
			table.insert(colors, ColorSequenceKeypoint.new(1, tint(ink)))
			if at < w and clear < 1 then
				table.insert(clears, NumberSequenceKeypoint.new(at / w - 0.001, 0))
				table.insert(clears, NumberSequenceKeypoint.new(at / w, 1))
				clear = 1
			end
			table.insert(clears, NumberSequenceKeypoint.new(1, clear))
			table.insert(list, { color = ColorSequence.new(colors), clear = NumberSequence.new(clears) })
		end
		colors, clears, ink, clear = {}, { NumberSequenceKeypoint.new(0, 1) }, nil, 1
	end
	for x = 0, w - 1 do
		local cell = g.d[y * w + (if flip then w - 1 - x else x)]
		local see = if cell then 0 else 1
		if ink and cell and (cell ~= ink or see ~= clear) then
			if #colors + 3 > MOST_KEYS or #clears + 5 > MOST_KEYS then
				close(x)
			end
		end
		if cell and cell ~= ink then
			if ink then
				table.insert(colors, ColorSequenceKeypoint.new(x / w - 0.001, tint(ink)))
				table.insert(colors, ColorSequenceKeypoint.new(x / w, tint(cell)))
			else
				table.insert(colors, ColorSequenceKeypoint.new(0, tint(cell)))
			end
			ink = cell
		end
		if see ~= clear then
			if x == 0 then
				clears = { NumberSequenceKeypoint.new(0, see) }
			else
				table.insert(clears, NumberSequenceKeypoint.new(x / w - 0.001, clear))
				table.insert(clears, NumberSequenceKeypoint.new(x / w, see))
			end
			clear = see
		end
	end
	close(w)
	return list
end

local pictures: { [string]: Picture } = {}
local grids: { [string]: Grid } = {}
local function picture(key: string, w: number, h: number, paint: (g: Grid) -> (), flip: boolean?): Picture
	local name = if flip then key .. "~" else key
	local known = pictures[name]
	if known then
		return known
	end
	local g = grids[key]
	if not g then
		g = { w = w, h = h, d = {} }
		paint(g)
		grids[key] = g
	end
	local rows = table.create(h)
	for y = 0, h - 1 do
		rows[y + 1] = layers(g, y, flip == true)
	end
	local made: Picture = { w = w, h = h, rows = rows }
	pictures[name] = made
	return made
end

---- the pictures ----
function EmoteArt.bubble(word: string): Picture
	return picture("bubble" .. word, wide(word) + 10, 16, function(g)
		local n = wide(word) + 8
		rect(g, 2, 1, n - 2, 11, "#ffffff")
		rect(g, 1, 2, n, 9, "#ffffff")
		rect(g, 2, 11, n - 2, 1, "#cfd6e6")
		rect(g, n - 8, 12, 5, 1, "#ffffff")
		rect(g, n - 6, 13, 3, 1, "#ffffff")
		local x = 5
		for i = 1, #word do
			local letter = LETTERS[word:sub(i, i)]
			stamp(g, x, 4, letter, { ["1"] = INK })
			x += #letter[1] + 1
		end
		outline(g)
	end)
end

local KERNEL = { ".ww.", "wwwy", "wyww", ".wy." }
local CORN = { w = "#fff8e0", y = "#ffd766" }
function EmoteArt.kernel(): Picture
	return picture("kernel", 6, 6, function(g)
		stamp(g, 1, 1, KERNEL, CORN)
		outline(g)
	end)
end
function EmoteArt.bucket(frame: number): Picture
	return picture("bucket" .. frame, 22, 26, function(g)
		for i = 0, 5 do
			local jump = if frame == 1 and i % 3 == 1 then 1 else 0
			stamp(g, 3 + i * 2.6 + i % 2, 4 + (if i % 2 == 1 then 0 else 2) - jump, KERNEL, CORN)
		end
		for i = 0, 4 do
			stamp(g, 3 + i * 3, 7, KERNEL, CORN)
		end
		for y = 10, 23 do
			local n = (y - 10) // 5
			for x = 3 + n, 18 - n do
				local stripe = math.floor((x - 3 - n) / (16 - 2 * n) * 5)
				local dark = x > 14
				set(
					g,
					x,
					y,
					if stripe % 2 == 1
						then (if dark then "#d8dcea" else "#ffffff")
						else (if dark then RED[2] else RED[3])
				)
			end
		end
		rect(g, 3, 10, 16, 1, "#ffffff")
		rect(g, 3, 11, 16, 1, "#c9cede")
		outline(g)
	end)
end

-- Glasses fitted to a pet's own eyes. `gap`: cells between the eyes, 0 when only one eye shows (the side bar then runs
-- to the left, towards the back of the head).
function EmoteArt.glasses(kind: string, gap: number, flip: boolean?): Picture
	return picture(`glasses{kind}{gap}`, gap + 26, 16, function(g)
		local cx = (gap + 26) / 2
		local w = if gap > 0 then math.clamp(math.floor(gap * 0.8), 4, 9) else 7
		local h = if kind == "nerd" then math.min(7, w + 1) else math.clamp(w, 4, 6)
		local eyes = if gap > 0 then { cx - gap / 2, cx + gap / 2 } else { cx }
		local y = 8 - h // 2
		for i, eye in eyes do
			local x = math.round(eye - w / 2)
			if kind == "3d" then
				local blue = i == 2 or gap == 0
				rect(g, x - 1, y - 1, w + 2, h + 2, "#ffffff")
				rect(g, x, y, w, h, if blue then "#38c8f0" else "#f0384e")
				rect(g, x, y, 2, 1, if blue then "#a8efff" else "#ff9aa0")
			else
				rect(g, x - 1, y - 1, w + 2, h + 2, INK)
				rect(g, x, y, w, h, "#f4fbff")
				rect(g, x, y + h - 1, w, 1, "#c4dcee")
				rect(g, x + (w - 1) // 2, y + (h - 1) // 2, 2, 2, INK)
			end
		end
		local bar = if kind == "3d" then "#ffffff" else INK
		if gap > 0 then
			rect(
				g,
				math.round(eyes[1] + w / 2),
				y + (if kind == "nerd" then 2 else 0),
				math.max(1, math.round(gap - w)),
				1,
				bar
			)
		else
			rect(g, cx - w / 2 - 6, y, 7, 1, bar)
		end
		if kind == "3d" then
			outline(g)
		end
	end, flip)
end

function EmoteArt.glove(flip: boolean?): Picture
	return picture("glove", 19, 24, function(g)
		local w, s = "#ffffff", "#c9d3e8"
		for _, at in { { 4, 3 }, { 7, 1 }, { 10, 1 }, { 13, 3 } } do
			rect(g, at[1], at[2], 2, 9, w)
			set(g, at[1] + 1, at[2] + 8, s)
		end
		rect(g, 4, 9, 11, 7, w)
		rect(g, 13, 10, 2, 6, s)
		rect(g, 5, 16, 9, 1, s)
		rect(g, 1, 9, 3, 2, w)
		rect(g, 2, 11, 3, 2, w)
		rect(g, 3, 13, 2, 1, w)
		rect(g, 5, 18, 9, 2, w)
		rect(g, 5, 20, 9, 1, s)
		for _, x in { 6, 9, 12 } do
			rect(g, x, 3, 1, 6, INK)
		end
		for _, x in { 7, 9, 11 } do
			rect(g, x, 11, 1, 2, INK)
		end
		rect(g, 5, 17, 9, 1, INK)
		outline(g)
	end, flip)
end

function EmoteArt.card(score: number, gold: boolean): Picture
	return picture(`card{score}{gold}`, 24, 40, function(g)
		rect(g, 10, 24, 4, 14, BROWN[3])
		rect(g, 12, 24, 2, 14, BROWN[2])
		local a, b = if gold then GOLD[3] else "#fffaf0", if gold then GOLD[2] else "#cdbfae"
		rect(g, 2, 1, 20, 24, a)
		rect(g, 1, 2, 22, 22, a)
		rect(g, 2, 24, 20, 1, b)
		rect(g, 1, 23, 22, 1, b)
		outline(g)
		if score < 10 then
			digits(
				g,
				tostring(score),
				8,
				6,
				3,
				if gold then "#5a2c14" elseif score < 4 then "#d92c3a" else INK
			)
		else
			digits(g, tostring(score), 5, 8, 2, "#5a2c14")
		end
	end)
end

function EmoteArt.violin(): Picture
	return picture("violin", 13, 26, function(g)
		local wood, dark = ball(BROWN), "#2a1a14"
		ell(g, 6.5, 20, 4.6, 4.2, wood)
		ell(g, 6.5, 14.5, 3.6, 3.2, wood)
		rect(g, 4, 16, 5, 3, BROWN[3])
		rect(g, 6, 3, 1, 11, dark)
		rect(g, 5, 1, 3, 2, BROWN[2])
		set(g, 4, 2, BROWN[2])
		set(g, 8, 2, BROWN[2])
		outline(g)
		rect(g, 6, 11, 1, 11, "#f6e9c8")
		rect(g, 5, 18, 3, 1, dark)
		for _, at in { { 4, 17 }, { 8, 17 }, { 4, 19 }, { 8, 19 } } do
			set(g, at[1], at[2], dark)
		end
	end)
end
function EmoteArt.bow(): Picture
	return picture("bow", 26, 6, function(g)
		rect(g, 2, 1, 22, 1, BROWN[4])
		rect(g, 2, 2, 2, 2, BROWN[2])
		set(g, 22, 2, BROWN[2])
		rect(g, 4, 3, 19, 1, "#fff8ea")
		outline(g)
	end)
end
function EmoteArt.note(kind: number): Picture
	return picture("note" .. kind, 10, 11, function(g)
		local c = "#fff3b8"
		if kind == 1 then
			rect(g, 3, 1, 5, 2, c)
			rect(g, 3, 1, 1, 7, c)
			rect(g, 7, 1, 1, 6, c)
			rect(g, 1, 7, 3, 2, c)
			rect(g, 5, 6, 3, 2, c)
		else
			rect(g, 4, 1, 1, 7, c)
			rect(g, 5, 1, 2, 2, c)
			rect(g, 2, 7, 3, 2, c)
		end
		outline(g)
	end)
end
function EmoteArt.rose(): Picture
	return picture("rose", 11, 20, function(g)
		rect(g, 5, 8, 1, 10, "#2f8a3c")
		rect(g, 6, 12, 3, 1, "#4fb84f")
		rect(g, 7, 11, 2, 1, "#4fb84f")
		rect(g, 3, 14, 2, 1, "#4fb84f")
		ell(g, 5.5, 5, 3.6, 3.6, ball(RED))
		outline(g)
		rect(g, 4, 4, 3, 1, RED[1])
		set(g, 6, 5, RED[1])
		set(g, 4, 6, RED[1])
		rect(g, 3, 7, 5, 1, RED[2])
	end)
end

function EmoteArt.tomato(): Picture
	return picture("tomato", 17, 17, function(g)
		ell(g, 8.5, 9.5, 6, 5.4, ball(RED))
		outline(g)
		rect(g, 6, 4, 5, 1, "#4fb84f")
		rect(g, 8, 2, 1, 3, "#2f8a3c")
		set(g, 5, 5, "#4fb84f")
		set(g, 11, 5, "#4fb84f")
		set(g, 8, 5, "#4fb84f")
		set(g, 7, 5, "#2f8a3c")
	end)
end
-- What a tomato leaves on a face. `run`: 0 to 4, how far it has run down; `eyes`: the pet still looks out of it.
function EmoteArt.splat(gap: number, run: number, eyes: boolean): Picture
	return picture(`splat{gap}:{run}{eyes}`, 60, 60, function(g)
		local r = math.clamp(gap / 2 + 7, 10, 17)
		local cx, cy = 30, 24
		for k = 0, 10 do
			local a = k / 11 * 6.283 + 0.35 * chance(k, 3)
			local far, size = r * (0.82 + 0.34 * chance(k, 5)), 1.6 + 1.7 * chance(k, 8)
			ell(g, cx + math.cos(a) * far, cy + math.sin(a) * far * 0.86, size, size, RED[3])
		end
		ell(g, cx, cy, r * 0.92, r * 0.8, RED[3])
		for _, drip in { { -r * 0.55, 4, 3 }, { -1, 8, 3 }, { r * 0.5, 5, 4 } } do
			local x, long, w = drip[1], drip[2], drip[3]
			local n = math.round(long * run / 4)
			if n > 0 then
				rect(g, cx + x, cy + r * 0.5, w, math.floor(n + r * 0.3), RED[3])
				ell(g, cx + x + w / 2, cy + r * 0.8 + n, w / 2 + 0.5, w / 2 + 0.6, RED[3])
			end
		end
		local drawn = table.clone(g.d)
		for y = 1, g.h - 2 do
			for x = 1, g.w - 2 do
				local at = y * g.w + x
				if drawn[at] and (not drawn[at + g.w] or not drawn[at + 1]) then
					g.d[at] = RED[2]
				end
			end
		end
		rect(g, cx - r * 0.55, cy - r * 0.5, 4, 1, RED[4])
		rect(g, cx - r * 0.55 - 1, cy - r * 0.5 + 1, 2, 2, RED[4])
		for _, seed in { { -2, 4 }, { r * 0.55, -4 }, { -r * 0.7, 1 }, { 2, -r * 0.6 }, { r * 0.25, 5 } } do
			rect(g, cx + seed[1], cy + seed[2], 1, 2, "#ffe6a0")
		end
		outline(g)
		if eyes then
			for _, eye in if gap > 0 then { cx - gap / 2, cx + gap / 2 } else { cx } do
				local x = math.round(eye) - 2
				rect(g, x - 1, cy - 2, 6, 5, INK)
				rect(g, x, cy - 3, 4, 7, INK)
				rect(g, x, cy - 2, 4, 5, "#ffffff")
				rect(g, x + 1, cy, 2, 2, INK)
			end
		end
	end)
end

-- The bath, `n` cells wide between its walls. Both halves share one place: row 5 of the front is the top of the rim.
EmoteArt.TUB_RIM = 5
function EmoteArt.tubBack(n: number): Picture
	return picture("tubBack" .. n, n + 12, 12, function(g)
		rect(g, 4, 3, n + 4, 4, "#dfe7f5")
		rect(g, 6, 5, n, 6, "#8fa3c8")
		outline(g)
	end)
end
-- `level`: 0 to 3, how far the tears have run over.
function EmoteArt.tubFront(n: number, frame: number, level: number): Picture
	return picture(`tubFront{n}:{frame}:{level}`, n + 12, 28, function(g)
		local w, s, d = "#ffffff", "#c9d6ee", "#93a7cf"
		local last = n + 6
		for y = 9, 20 do
			local cut = if y < 15 then 0 else (y - 15) * (y - 15) // 5
			for x = 6 + cut, last - 1 - cut do
				set(
					g,
					x,
					y,
					if y > 18 or x > last - 5 - cut then d elseif x > last - 11 - cut or y > 16 then s else w
				)
			end
		end
		rect(g, 3, 6, n + 6, 4, w)
		rect(g, 3, 9, n + 6, 1, s)
		rect(g, 4, 5, n + 4, 1, w)
		for side = 0, 1 do
			local x = if side == 0 then 12 else n - 4
			local out = if side == 0 then -1 else 1
			rect(g, x, 21, 4, 2, GOLD[3])
			rect(g, x + (if side == 0 then -1 else 2), 22, 3, 3, if side == 0 then GOLD[3] else GOLD[2])
			rect(g, x + (if side == 0 then -2 else 1), 24, 5, 1, GOLD[2])
			set(g, x + out, 21, GOLD[3])
		end
		outline(g)
		if level > 0 then
			for x = 5, n + 6 do
				local high = math.round(1.2 + math.sin(x * 0.55 + frame * 1.57) * 1.2)
				rect(g, x, 5 - high, 1, high + 1, "#5cc9f5")
				set(g, x, 5 - high, "#e4fbff")
			end
			for _, run in { { 0.08, 7 }, { 0.38, 10 }, { 0.67, 5 }, { 0.92, 8 } } do
				local x, long = math.round(4 + run[1] * n), math.round(run[2] * level / 3)
				rect(g, x, 5, 3, long, "#5cc9f5")
				rect(g, x, 5, 1, long, "#a6e6ff")
				rect(g, x, 5 + long, 3, 1, "#e4fbff")
			end
		end
	end)
end
function EmoteArt.duck(flip: boolean?): Picture
	return picture("duck", 19, 17, function(g)
		ell(g, 8, 11, 6, 4.4, ball(DUCK))
		ell(g, 11.5, 5.5, 3.8, 3.8, ball(DUCK))
		rect(g, 1, 7, 2, 3, "#ffd23f")
		rect(g, 15, 5, 3, 2, "#ff8a2a")
		rect(g, 15, 6, 3, 1, "#d9601a")
		outline(g)
		rect(g, 12, 4, 2, 2, INK)
		set(g, 12, 4, "#ffffff")
		rect(g, 5, 10, 4, 1, "#e8ac1c")
		rect(g, 6, 11, 3, 1, "#e8ac1c")
	end, flip)
end

-- A brain `n` cells from its middle to its side.
function EmoteArt.brain(n: number): Picture
	return picture("brain" .. n, 2 * n + 8, math.round(n * 1.5) + 8, function(g)
		local cx, cy, ry = n + 4, n * 0.75 + 4, n * 0.72
		ell(g, cx, cy, n, ry, function(a, b)
			return PINK[math.min(4, lit(a, b))]
		end)
		for i = 0, 5 do
			local a = math.pi + (i + 0.5) / 6 * math.pi
			ell(
				g,
				cx + math.cos(a) * n * 0.82,
				cy + math.sin(a) * ry * 0.8,
				n * 0.27,
				n * 0.25,
				function(p, q)
					return PINK[math.clamp(lit(p, q), 2, 5)]
				end
			)
		end
		outline(g)
		local fold = PINK[1]
		for y = math.round(cy - ry), cy + ry - 1.01 do
			set(g, cx + (if y % 4 < 2 then 0 else 1), y, fold)
		end
		for _, side in { -1, 1 } do
			for k = 0, 2 do
				local x, y = cx + side * n * (0.3 + 0.24 * k), cy - ry * 0.35 + k % 2 * ry * 0.35
				local w = math.max(2, math.round(n * 0.22))
				rect(g, x - w / 2, y, w, 1, fold)
				set(g, x + side * w / 2, y + 1, fold)
				set(g, x + side * w / 2, y + 2, fold)
				rect(g, x - w / 2, y + math.round(ry * 0.55), w, 1, fold)
			end
		end
	end)
end
function EmoteArt.bulb(on: boolean): Picture
	return picture(`bulb{on}`, 13, 18, function(g)
		local glass = if on
			then { "#e0a020", "#ffc93f", "#ffe680", "#fff3b8", "#ffffff" }
			else { "#5b6a88", "#7f90b0", "#a6b6d2", "#cbd8ec", "#ffffff" }
		ell(g, 6.5, 6.5, 4.6, 4.8, ball(glass))
		rect(g, 5, 11, 3, 1, glass[2])
		rect(g, 4, 12, 5, 3, "#8a93a8")
		rect(g, 4, 13, 5, 1, "#5b637a")
		rect(g, 5, 15, 3, 1, "#5b637a")
		outline(g)
		local wire = if on then "#d9601a" else "#5b6a88"
		rect(g, 5, 7, 1, 3, wire)
		rect(g, 7, 7, 1, 3, wire)
	end)
end
-- Plus, equals, pi, times.
function EmoteArt.sign(kind: number): Picture
	return picture("sign" .. kind, 9, 9, function(g)
		local c = "#ffffff"
		if kind == 0 then
			rect(g, 1, 4, 7, 1, c)
			rect(g, 4, 1, 1, 7, c)
		elseif kind == 1 then
			rect(g, 1, 3, 7, 1, c)
			rect(g, 1, 5, 7, 1, c)
		elseif kind == 2 then
			rect(g, 1, 2, 7, 1, c)
			rect(g, 2, 2, 1, 6, c)
			rect(g, 6, 2, 1, 6, c)
		else
			for i = 1, 7 do
				set(g, i, i, c)
				set(g, 8 - i, i, c)
			end
		end
		outline(g)
	end)
end

-- One googly eye looking "left", "middle" or "right", or closed ("blink").
function EmoteArt.googly(look: string): Picture
	return picture("googly" .. look, 19, 19, function(g)
		ell(g, 9.5, 9.5, 7.4, 7.4, function(a, b)
			return if a * a + b * b > 0.78 and b > 0 then "#d5dbe8" else "#ffffff"
		end)
		outline(g)
		if look == "blink" then
			ell(g, 9.5, 9.5, 7.4, 7.4, "#e9b08a")
			rect(g, 2, 10, 15, 1, INK)
			rect(g, 3, 11, 13, 1, "#b87a58")
			return
		end
		for _, at in { { 3, 8 }, { 4, 9 }, { 15, 6 }, { 14, 7 }, { 4, 13 }, { 5, 12 } } do
			set(g, at[1], at[2], "#f08a8a")
		end
		local side = if look == "right" then 1 elseif look == "left" then -1 else 0
		ell(g, 9.5 + side * 2.4, 9.5, 2.7, 2.7, INK)
		set(g, 9 + (if side > 0 then 2 elseif side < 0 then -3 else 0), 8, "#ffffff")
	end)
end
function EmoteArt.drop(): Picture
	return picture("drop", 8, 11, function(g)
		rect(g, 3, 1, 1, 2, "#8fdcff")
		rect(g, 2, 3, 3, 2, "#8fdcff")
		rect(g, 1, 5, 5, 3, "#5cc9f5")
		rect(g, 2, 8, 3, 1, "#3aa9e4")
		set(g, 2, 5, "#ffffff")
		outline(g)
	end)
end

-- A clown's wig for a head `w` cells wide; the middle of the head's top sits at `wigFoot(w)` of its height.
function EmoteArt.wigFoot(w: number): number
	return ((w / 2 + 3) * 0.72 + 6) / (math.round(w * 0.62) + 22)
end
function EmoteArt.wig(w: number): Picture
	return picture("wig" .. w, w + 22, math.round(w * 0.62) + 22, function(g)
		local cx, r = (w + 22) / 2, w / 2 + 3
		local cy, n = r * 0.72 + 6, 9
		for back = 1, 0, -1 do
			for i = 0, n - 1 do
				local a = math.pi * 0.92 + i / (n - 1) * math.pi * 1.16
				local far = if back == 1 then r else r - 3.5
				local c = CURLS[math.min(6, math.floor(i / n * 6) + 1)]
				ell(g, cx + math.cos(a) * far * 1.02, cy + math.sin(a) * far * 0.78, 4, 3.8, function(p, q)
					local light = lit(p, q)
					return if light > 3
						then mix(c, "#ffffff", 0.4)
						elseif light < 2 then mix(c, INK, 0.35)
						else c
				end)
			end
		end
		outline(g, mix(INK, "#3a1a40", 0.4))
		for i = 0, n - 1 do
			local a = math.pi * 0.92 + i / (n - 1) * math.pi * 1.16
			local x, y = cx + math.cos(a) * (r - 1), cy + math.sin(a) * (r - 1) * 0.78
			local c = mix(CURLS[math.min(6, math.floor(i / n * 6) + 1)], INK, 0.35)
			set(g, x, y, c)
			set(g, x + 1, y, c)
			set(g, x + 1, y + 1, c)
		end
	end)
end
function EmoteArt.nose(): Picture
	return picture("nose", 11, 11, function(g)
		ell(g, 5.5, 5.5, 3.9, 3.9, ball({ "#a01020", "#d01c2c", "#ff3a40", "#ff8a80", "#ffffff" }))
		outline(g)
	end)
end
function EmoteArt.horn(squeezed: boolean, flip: boolean?): Picture
	return picture(`horn{squeezed}`, 30, 17, function(g)
		ell(
			g,
			if squeezed then 8 else 6.5,
			8.5,
			if squeezed then 3.2 else 4.8,
			if squeezed then 5.2 else 4.8,
			ball({ "#1c1a28", "#2e2a40", "#474260", "#6e678c", "#a8a2c4" })
		)
		rect(g, 11, 7, 9, 3, GOLD[3])
		rect(g, 11, 7, 9, 1, GOLD[4])
		rect(g, 11, 9, 9, 1, GOLD[2])
		rect(g, 12, 6, 2, 5, GOLD[2])
		for x = 19, 26 do
			local h = 2 + math.floor((x - 19) * 0.7)
			rect(g, x, 9 - h, 1, h * 2, GOLD[3])
			set(g, x, 9 - h, GOLD[4])
			set(g, x, 8 + h, GOLD[2])
		end
		rect(g, 26, 2, 1, 13, GOLD[4])
		outline(g)
	end, flip)
end

---- the small pictures on buttons and Shop cards: at most 34 x 18 cells ----
local ICONS: { [string]: () -> Picture } = {
	GG = function()
		return EmoteArt.bubble("GG")
	end,
	Haha = function()
		return EmoteArt.bubble("HAHA")
	end,
	Nice = function()
		return EmoteArt.bubble("NICE")
	end,
	Oops = function()
		return EmoteArt.bubble("OOPS")
	end,
	Popcorn = function()
		return picture("iconPopcorn", 18, 18, function(g)
			for i = 0, 3 do
				stamp(g, 1 + i * 4, if i % 2 == 1 then 1 else 3, KERNEL, CORN)
			end
			for i = 0, 2 do
				stamp(g, 3 + i * 4, 5, KERNEL, CORN)
			end
			for y = 8, 16 do
				local n = (y - 7) // 4
				for x = 2 + n, 15 - n do
					local stripe = (x - 2) // 3
					set(
						g,
						x,
						y,
						if stripe % 2 == 1
							then (if x > 12 then "#d8dcea" else "#ffffff")
							else (if x > 12 then RED[2] else RED[3])
					)
				end
			end
			rect(g, 2, 8, 14, 1, "#ffffff")
			outline(g)
		end)
	end,
	SlowClap = function()
		return picture("iconClap", 25, 18, function(g)
			local w, s = "#ffffff", "#c9d3e8"
			-- Two flat hands about to meet, thumbs up.
			for side = 0, 1 do
				local function put(x: number, y: number, wd: number, h: number, ink: string)
					rect(g, if side == 0 then x else 25 - x - wd, y, wd, h, ink)
				end
				put(6, 3, 4, 10, w)
				put(5, 5, 5, 8, w)
				put(9, 4, 1, 9, s)
				put(3, 5, 2, 4, w)
				put(4, 8, 2, 3, w)
				put(5, 13, 5, 1, s)
				put(5, 15, 5, 2, w)
				put(5, 16, 5, 1, s)
			end
			outline(g)
			for side = 0, 1 do
				rect(g, if side == 0 then 5 else 15, 14, 5, 1, INK)
				rect(g, if side == 0 then 7 else 17, 4, 1, 4, INK)
			end
			rect(g, 12, 1, 1, 2, "#ffe28a")
			set(g, 10, 1, "#ffe28a")
			set(g, 14, 1, "#ffe28a")
		end)
	end,
	TinyViolin = function()
		return picture("iconViolin", 22, 18, function(g)
			-- Lying on its side, the bow across it.
			local wood = ball(BROWN)
			ell(g, 6, 11, 4.4, 4.6, wood)
			ell(g, 11.5, 11, 3.4, 3.6, wood)
			rect(g, 7, 9, 5, 4, BROWN[3])
			rect(g, 11, 11, 9, 1, "#2a1a14")
			rect(g, 18, 10, 3, 3, BROWN[2])
			outline(g)
			rect(g, 4, 11, 10, 1, "#f6e9c8")
			rect(g, 5, 10, 1, 3, "#2a1a14")
			for i = 0, 13 do
				local x, y = 4 + i, 15 - i
				set(g, x, y, "#fff8ea")
				set(g, x + 1, y, INK)
				set(g, x - 1, y, INK)
			end
		end)
	end,
	ScoreCard = function()
		return picture("iconCard", 16, 18, function(g)
			rect(g, 7, 13, 2, 4, BROWN[3])
			rect(g, 2, 1, 12, 12, "#fffaf0")
			rect(g, 1, 2, 14, 10, "#fffaf0")
			rect(g, 2, 12, 12, 1, "#cdbfae")
			outline(g)
			digits(g, "0", 5, 2, 2, "#d92c3a")
		end)
	end,
	Tomato = function()
		return EmoteArt.tomato()
	end,
	CrybabyBath = function()
		return picture("iconBath", 26, 18, function(g)
			local w, s = "#ffffff", "#c9d6ee"
			for y = 9, 14 do
				local cut = if y < 13 then 0 else (y - 12)
				rect(g, 4 + cut, y, 18 - 2 * cut, 1, if y > 12 then s else w)
			end
			rect(g, 2, 8, 22, 2, w)
			rect(g, 20, 10, 2, 3, s)
			rect(g, 6, 15, 3, 2, GOLD[3])
			rect(g, 17, 15, 3, 2, GOLD[3])
			outline(g)
			for x = 3, 22 do
				rect(g, x, if x % 6 < 3 then 6 else 7, 1, 2, "#5cc9f5")
			end
			rect(g, 5, 9, 2, 4, "#5cc9f5")
			rect(g, 14, 9, 2, 3, "#5cc9f5")
			for _, x in { 7, 17 } do
				rect(g, x, 1, 1, 1, "#8fdcff")
				rect(g, x - 1, 2, 3, 2, "#5cc9f5")
				set(g, x - 1, 2, "#e4fbff")
			end
		end)
	end,
	BigBrain = function()
		return EmoteArt.brain(7)
	end,
	TheStare = function()
		return picture("iconStare", 26, 15, function(g)
			for _, cx in { 7, 19 } do
				ell(g, cx, 7.5, 5.6, 6, "#ffffff")
			end
			outline(g)
			for _, cx in { 7, 19 } do
				ell(g, cx + 1.5, 7.5, 2.2, 2.4, INK)
				set(g, cx + 1, 6, "#ffffff")
			end
		end)
	end,
	Clowned = function()
		return picture("iconClown", 24, 18, function(g)
			for i = 0, 6 do
				local a = math.pi * 0.94 + i / 6 * math.pi * 1.12
				local c = CURLS[math.min(6, i + 1)]
				ell(g, 12 + math.cos(a) * 8, 10 + math.sin(a) * 6.4, 3.2, 3, function(p, q)
					return if lit(p, q) > 3 then mix(c, "#ffffff", 0.4) else c
				end)
			end
			outline(g)
			ell(g, 12, 12, 4, 4, ball({ "#a01020", "#d01c2c", "#ff3a40", "#ff8a80", "#ffffff" }))
			local edge = {}
			for y = 7, 16 do
				for x = 7, 16 do
					local d = math.sqrt((x + 0.5 - 12) ^ 2 + (y + 0.5 - 12) ^ 2)
					if d > 4 and d <= 5 then
						table.insert(edge, { x, y })
					end
				end
			end
			for _, at in edge do
				set(g, at[1], at[2], INK)
			end
		end)
	end,
}
-- A laughing face, for the button that opens the row of emotes on small screens.
function EmoteArt.laugh(): Picture
	return picture("laugh", 19, 19, function(g)
		ell(g, 9, 9, 8, 8, ball(GOLD))
		stamp(g, 4, 6, {
			".ii.....ii.",
			"i..i...i..i",
			"...........",
			".iiiiiiiii.",
			".iwwwwwwwi.",
			".irrrrrrri.",
			"..irrrrri..",
			"...iiiii...",
		}, { i = INK, w = "#ffffff", r = "#b81f2c" })
		outline(g)
	end)
end
function EmoteArt.icon(id: string): Picture?
	local draw = ICONS[id]
	return if draw then draw() else nil
end

return EmoteArt
