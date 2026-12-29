--!strict
-- The balloon sets: three different balloons that belong together, each drawn on a small grid of pixels (one pixel is two
-- of the pets' units) and redrawn 12 times a second. Balloons.luau puts the grids on screen; the pictures were
-- designed in docs/balloon_preview.
--
-- A set's `frame` turns the moment into a short list of numbers, and `paint` draws only from that list, so a picture
-- that has been drawn once is kept and shown again.

local BalloonArt = {}

local W, H = 33, 38
local CX, CY = 16.5, 16.5
BalloonArt.W, BalloonArt.H, BalloonArt.CX, BalloonArt.CY = W, H, CX, CY
-- Added to a colour's number: the pixel is see-through.
local FAINT = 0x4000
BalloonArt.FAINT = FAINT
local POP_SECONDS = 1.25

export type Moment = {
	climb: number, -- 0 to 1
	rush: number, -- seconds spent climbing: what speeds up with the climb runs on this
	x: number, -- where the balloon hangs, in the pets' units
	y: number,
	scared: boolean, -- a neighbour has just popped
	word: string,
	flip: number, -- a letter turning over: 1 faces the player
	fuse: number?, -- share of the answer clock left; nil when there is no clock
}
export type Info = { tie: number?, low: number? } -- where the string is tied, when it is not the lowest middle pixel
type Paint = (g: buffer, i: number, p: { number }, info: Info) -> ()
export type Dot = (x: number, y: number, size: number, color: Color3) -> ()
export type Loose = { x: number, y: number, turn: number, scale: number }
export type Set = {
	line: Color3,
	upright: boolean?, -- never tilts
	tall: number?, -- how far it stands above the others, in the pets' units
	gap: number?, -- from one balloon to the next, for wide ones
	behind: boolean?, -- what a pop throws off flies behind it
	seconds: number?, -- how long a pop lasts, when it is not POP_SECONDS
	keep: boolean, -- pictures come back, so they are worth keeping
	frame: (i: number, t: number, s: Moment) -> { number },
	paint: Paint,
	-- What is left of a balloon that popped: `a` runs from 0 to 1. Draws into the empty grid, places it and adds dots.
	pop: (g: buffer, i: number, a: number, last: { number }, at: Loose, dot: Dot) -> (),
}

-- Colours are numbers; 0 is an empty pixel.
local palette: { Color3 } = {}
local numbers: { [string]: number } = {}
local function ink(hex: string): number
	local known = numbers[hex]
	if known then
		return known
	end
	table.insert(palette, Color3.fromHex(hex))
	numbers[hex] = #palette
	return #palette
end
BalloonArt.palette = palette
local function mix(a: string, b: string, u: number): number
	return ink("#" .. Color3.fromHex(a):Lerp(Color3.fromHex(b), u):ToHex())
end
local function ramp(a: string, b: string, c: string, d: string, e: string): { number }
	return { ink(a), ink(b), ink(c), ink(d), ink(e) }
end

local DARK = "#1b1726"
local INK, WHITE = ink(DARK), ink("#ffffff")
local LINE_WHITE = Color3.fromHex("#FFF8EA")

local function put(g: buffer, x: number, y: number, c: number)
	x, y = math.floor(x), math.floor(y)
	if x >= 0 and y >= 0 and x < W and y < H then
		buffer.writeu16(g, (y * W + x) * 2, c)
	end
end
local function at(g: buffer, x: number, y: number): number
	if x < 0 or y < 0 or x >= W or y >= H then
		return 0
	end
	return buffer.readu16(g, (y * W + x) * 2)
end
local function rect(g: buffer, x: number, y: number, w: number, h: number, c: number)
	for j = 0, h - 1 do
		for i = 0, w - 1 do
			put(g, x + i, y + j, c)
		end
	end
end
local function stamp(g: buffer, x: number, y: number, rows: { string }, c: number)
	for j, row in rows do
		for i = 1, #row do
			if row:byte(i) ~= 46 then
				put(g, x + i - 1, y + j - 1, c)
			end
		end
	end
end
-- Light from the upper left: 1 darkest to 5 lightest.
local function lit(nx: number, ny: number): number
	local z = math.sqrt(math.max(0, 1 - nx * nx - ny * ny))
	local l = -0.48 * nx - 0.58 * ny + 0.66 * z
	return if l < 0.08 then 1 elseif l < 0.42 then 2 elseif l < 0.82 then 3 elseif l < 0.955 then 4 else 5
end
-- An ellipse; `taper` narrows its lower half like a balloon.
local function ellipse(
	g: buffer,
	cx: number,
	cy: number,
	rx: number,
	ry: number,
	taper: number,
	shade: (nx: number, ny: number, x: number, y: number) -> number
)
	for y = math.max(0, math.floor(cy - ry - 1)), math.min(H - 1, math.floor(cy + ry + 1)) do
		local ny = (y + 0.5 - cy) / ry
		local narrow = if ny > 0 then 1 - taper * ny * ny else 1
		for x = math.max(0, math.floor(cx - rx - 1)), math.min(W - 1, math.floor(cx + rx + 1)) do
			local nx = (x + 0.5 - cx) / (rx * narrow)
			if nx * nx + ny * ny <= 1 then
				put(g, x, y, shade(nx, ny, x, y))
			end
		end
	end
end
local function polygon(g: buffer, points: { number }, shade: (x: number, y: number) -> number)
	local count = #points / 2
	local x0, y0, x1, y1 = W, H, 0, 0
	for k = 1, count do
		x0, x1 = math.min(x0, points[k * 2 - 1]), math.max(x1, points[k * 2 - 1])
		y0, y1 = math.min(y0, points[k * 2]), math.max(y1, points[k * 2])
	end
	for y = math.max(0, math.floor(y0)), math.min(H - 1, math.floor(y1)) do
		for x = math.max(0, math.floor(x0)), math.min(W - 1, math.floor(x1)) do
			local px, py, inside = x + 0.5, y + 0.5, false
			local j = count
			for k = 1, count do
				local ax, ay, bx, by = points[k * 2 - 1], points[k * 2], points[j * 2 - 1], points[j * 2]
				if (ay > py) ~= (by > py) and px < (bx - ax) * (py - ay) / (by - ay) + ax then
					inside = not inside
				end
				j = k
			end
			if inside then
				put(g, x, y, shade(x, y))
			end
		end
	end
end
local before = buffer.create(W * H * 2)
local function outline(g: buffer, c: number)
	buffer.copy(before, 0, g)
	local across, down = 2, W * 2
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local n = (y * W + x) * 2
			if
				buffer.readu16(before, n) == 0
				and (
					(x > 0 and buffer.readu16(before, n - across) ~= 0)
					or (x < W - 1 and buffer.readu16(before, n + across) ~= 0)
					or (y > 0 and buffer.readu16(before, n - down) ~= 0)
					or (y < H - 1 and buffer.readu16(before, n + down) ~= 0)
				)
			then
				buffer.writeu16(g, n, c)
			end
		end
	end
end
local function plain(c: number): (number, number) -> number
	return function()
		return c
	end
end
local function knot(g: buffer, r: { number })
	rect(g, 15, 25, 3, 1, r[2])
	rect(g, 14, 26, 5, 1, r[3])
	put(g, 14, 26, r[4])
	put(g, 18, 26, r[1])
end
local function blinks(t: number, i: number, every: number): boolean
	return (t + (i - 1) * 1.31) % every < 0.13
end
local function flag(on: boolean): number
	return if on then 1 else 0
end
local function round(x: number): number
	return math.floor(x + 0.5)
end
local function ease(u: number): number
	return u * u * (3 - 2 * u)
end
local function out(u: number): number
	return 1 - (1 - u) * (1 - u)
end
-- The path of a balloon that lets go of its air.
local function whizz(a: number, side: number, i: number): (number, number)
	return side * (math.sin(a * 11 + i - 1) * 26 + a * 30), -a * 130 + math.sin(a * 17) * 16
end

local sets: { [string]: Set } = {}
BalloonArt.sets = sets

-- The two that are ordinary balloons.
do
	local RAMPS = {
		ramp("#2a5fb0", "#3f86dc", "#5fb0f5", "#9ad6ff", "#d8f3ff"),
		ramp("#b8650f", "#e39320", "#ffc53d", "#ffe07a", "#fff5c2"),
		ramp("#a53a72", "#dc5b93", "#ff8fb8", "#ffbdd5", "#ffe6ef"),
	}
	local function rubber(g: buffer, i: number)
		local r = RAMPS[i]
		knot(g, r)
		ellipse(g, CX, CY, 7.5, 8.6, 0.18, function(nx, ny)
			return r[lit(nx, ny)]
		end)
		outline(g, INK)
		local shine = ink("#fff8ea")
		rect(g, 11, 10, 2, 3, shine)
		rect(g, 12, 9, 2, 1, shine)
		put(g, 11, 14, shine)
	end
	-- The white snap of a pop; `reach` is how far it has flown.
	local function snap(reach: number, dot: Dot)
		for n = 0, 7 do
			for m = 0, 2 do
				local q, d = n * math.pi / 4, reach + m * 3
				dot(math.cos(q) * d, math.sin(q) * d, 2, LINE_WHITE)
			end
		end
	end

	-- Classics: what everyone starts with. Nothing on them moves, so that every other set is something to want.
	sets.Classics = {
		line = Color3.fromHex("#EBDBBD"),
		seconds = 0.2,
		keep = true,
		frame = function()
			return { 0 }
		end,
		paint = function(g, i)
			rubber(g, i)
		end,
		pop = function(_, _, a, _, _, dot)
			snap(6 + a * 24, dot)
		end,
	}

	-- The Crew: three friends with moods.
	local k, w, tongue = ink("#241a33"), ink("#fff8ea"), ink("#ff6f7d")
	local blush, rose = ink("#ff9fb5"), ink("#ff6f9c")
	local IDLE, UP, SCARED = 0, 1, 2
	sets.Crew = {
		line = Color3.fromHex("#EBDBBD"),
		keep = true,
		-- mood, look, blink, breath, the sleeper's Z (x, y; -1 without)
		frame = function(i, t, s)
			local mood = if s.scared then SCARED elseif s.climb > 0.35 then UP else IDLE
			if mood == SCARED then
				return { mood, 0, 0, 0, -1, -1 }
			end
			local look = round(math.sin(t * 0.9 + (i - 1) * 2) * 1.2)
			if i == 3 then
				if mood == UP then
					return { mood, 0, 0, 0, -1, -1 }
				end
				local z = (t * 0.55) % 1.4
				return {
					mood,
					0,
					0,
					flag((t * 0.8) % 1 < 0.75),
					if z < 1 then math.floor(z * 4) else -1,
					math.floor(z * 7),
				}
			end
			return { mood, look, flag(blinks(t, i, 3.7)), 0, -1, -1 }
		end,
		paint = function(g, i, p)
			rubber(g, i)
			local mood, look, blink = p[1], p[2], p[3] == 1
			if mood == SCARED then
				rect(g, 12, 13, 3, 4, w)
				rect(g, 18, 13, 3, 4, w)
				rect(g, 13, 14, 1, 2, k)
				rect(g, 19, 14, 1, 2, k)
				rect(g, 15, 19, 3, 3, k)
				put(g, 16, 21, tongue)
				return
			end
			if i == 1 then
				if blink then
					rect(g, 12, 16, 3, 1, k)
					rect(g, 18, 16, 3, 1, k)
				else
					rect(g, 12 + look, 14, 2, 3, k)
					rect(g, 19 + look, 14, 2, 3, k)
					put(g, 12 + look, 14, w)
					put(g, 19 + look, 14, w)
				end
				if mood == UP then
					rect(g, 14, 18, 5, 3, k)
					rect(g, 15, 21, 3, 1, k)
					rect(g, 15, 20, 3, 1, tongue)
				else
					put(g, 14, 18, k)
					rect(g, 15, 19, 3, 1, k)
					put(g, 18, 18, k)
				end
				rect(g, 10, 17, 2, 1, blush)
				rect(g, 21, 17, 2, 1, blush)
			elseif i == 2 then
				-- The grumpy one, who never admits that it is fun.
				put(g, 11, 12, k)
				rect(g, 12, 13, 3, 1, k)
				rect(g, 18, 13, 3, 1, k)
				put(g, 21, 12, k)
				if blink then
					rect(g, 12, 16, 3, 1, k)
					rect(g, 18, 16, 3, 1, k)
				else
					rect(g, 12 + look, 14, 2, 3, k)
					rect(g, 19 + look, 14, 2, 3, k)
					put(g, 12 + look, 15, w)
					put(g, 19 + look, 15, w)
				end
				if mood == UP then
					rect(g, 14, 20, 4, 1, k)
					put(g, 18, 19, k)
				else
					put(g, 14, 20, k)
					rect(g, 15, 19, 3, 1, k)
					put(g, 18, 20, k)
				end
			else
				if mood == UP then
					rect(g, 12, 13, 3, 4, w)
					rect(g, 18, 13, 3, 4, w)
					rect(g, 13, 14, 2, 2, k)
					rect(g, 18, 14, 2, 2, k)
					rect(g, 15, 19, 3, 2, k)
				else
					rect(g, 12, 15, 3, 1, k)
					put(g, 11, 14, k)
					rect(g, 18, 15, 3, 1, k)
					put(g, 21, 14, k)
					if p[4] == 1 then
						rect(g, 16, 18, 2, 2, k)
						put(g, 17, 18, tongue)
					else
						rect(g, 16, 19, 2, 1, k)
					end
					if p[5] >= 0 then
						local x, y = 22 + p[5], 9 - p[6]
						rect(g, x, y, 3, 1, w)
						put(g, x + 1, y + 1, w)
						rect(g, x, y + 2, 3, 1, w)
					end
				end
				rect(g, 10, 17, 2, 1, rose)
				rect(g, 21, 17, 2, 1, rose)
			end
		end,
		-- A sharp snap, then the empty rubber flutters down, still pulling a face.
		pop = function(g, i, a, _, loose, dot)
			if a < 0.16 then
				snap(6 + a * 150, dot)
			end
			if a <= 0.05 then
				return
			end
			local r = RAMPS[i]
			local wave = if math.sin(a * 16) > 0 then 1 else 0
			polygon(g, {
				9,
				11 + wave,
				14,
				9,
				20,
				10,
				24,
				13 - wave,
				22,
				18,
				19,
				17 + wave,
				17,
				23,
				14,
				23,
				14,
				18,
				10,
				17,
			}, function(x, y)
				return if x + y < 24 then r[4] elseif x + y > 36 then r[2] else r[3]
			end)
			outline(g, INK)
			for _, x in { 12, 18 } do
				put(g, x, 12, INK)
				put(g, x + 2, 12, INK)
				put(g, x + 1, 13, INK)
				put(g, x, 14, INK)
				put(g, x + 2, 14, INK)
			end
			loose.x = math.sin(a * 8) * 14
			loose.y = -10 * math.sin(math.min(1, a * 4) * math.pi) + a * a * 92
			loose.turn = math.deg(math.sin(a * 8) * 0.5)
			loose.scale = if a > 0.85 then (1 - a) / 0.15 else 1
		end,
	}
end

-- Puffers: pufferfish that blow up when the pet climbs. All three swim to the right.
do
	local RAMPS = {
		ramp("#a8620f", "#d98c1c", "#ffbe3b", "#ffdc78", "#fff2bd"),
		ramp("#0f6f78", "#1a9d9c", "#36cfc0", "#86eed8", "#d8fff2"),
		ramp("#5b35a8", "#7d50d6", "#a67cf5", "#cbacff", "#eee0ff"),
	}
	local BELLY = ramp("#b9a27a", "#dccb9f", "#f8ebcc", "#fffaf0", "#ffffff")
	local lip, under, cheek = ink("#e2566f"), ink("#c23a5a"), ink("#ff9f9a")
	local STEPS = 10
	local paint: Paint = function(g, i, p, _)
		local r = RAMPS[i]
		local full, wag, flap, blink = p[1] / STEPS, p[2], p[3], p[4] == 1
		local R, big = 6 + 2 * full, full > 0.5
		local cx, cy = 17, 15.5
		local length = 0.3 + 2.7 * full
		for q = 0, 15 do
			local angle = (q + 0.5) / 16 * math.pi * 2
			local e, f = math.cos(angle), math.sin(angle)
			if math.abs(e) <= 0.9 and f <= 0.9 then
				local x, y = cx + e * (R - 0.8), cy + f * (R - 0.8)
				polygon(g, {
					x - f * 1.2,
					y + e * 1.2,
					x + f * 1.2,
					y - e * 1.2,
					x + e * (length + 1),
					y + f * (length + 1),
				}, plain(if f > 0.25 then BELLY[2] else r[2]))
			end
		end
		local tail = math.floor(cx - R - 4)
		polygon(g, {
			cx - R + 1,
			cy - 1.6,
			cx - R + 1,
			cy + 1.8,
			tail,
			cy + 4.4 - wag,
			tail + 1.4,
			cy,
			tail,
			cy - 3.4 - wag,
		}, function(x, y)
			return if (x + y) % 3 ~= 0 then r[2] else r[4]
		end)
		if not big then
			polygon(g, { cx - 3, cy - R + 1.4, cx - 1, cy - R - 2.4, cx + 3, cy - R + 1.4 }, plain(r[2]))
		end
		rect(g, 15, cy + R - 0.5, 3, 2, BELLY[2])
		rect(g, 14, cy + R + 1.5, 5, 1, BELLY[3])
		ellipse(g, cx, cy, R, R * 0.98, 0, function(nx, ny)
			return (if ny > 0.26 + 0.2 * nx then BELLY else r)[lit(nx, ny)]
		end)
		rect(g, cx - 3.4, cy - R + 2.2, 2, 1, r[2])
		rect(g, cx - 0.6, cy - R + 1.1, 2, 1, r[2])
		rect(g, cx - 4.8, cy - 1.2, 2, 1, r[2])
		rect(g, cx - 2.2, cy - 1.9, 2, 1, r[2])
		outline(g, INK)
		local ex, ey = math.floor(cx + R * 0.18), math.floor(cy - 3.4)
		local size = if big then 5 else 4
		if blink and not big then
			rect(g, ex, ey + 2, 4, 1, INK)
		else
			local pupil = ex + (if big then 2 else 1)
			rect(g, ex, ey + 1, size, size - 2, WHITE)
			rect(g, ex + 1, ey, size - 2, size, WHITE)
			rect(g, pupil, ey + 1, 2, if big then 2 else 3, INK)
			put(g, pupil, ey + 1, WHITE)
		end
		local mx, my = math.floor(cx + R - 1.6), math.floor(cy + 1.4)
		if big then
			rect(g, mx, my, 3, 3, lip)
			rect(g, mx + 1, my + 1, 2, 1, INK)
		else
			rect(g, mx, my, 2, 1, lip)
			rect(g, mx, my + 1, 2, 1, under)
		end
		rect(g, ex - 1, my, 2, 1, cheek)
		rect(g, cx - 3, cy + 1 - flap, 3, 2, r[4])
		rect(g, cx - 4, cy + 2 - flap, 3, 2, r[3])
		rect(g, cx - 4, cy + 4 - flap, 2, 1, r[2])
	end
	sets.Puffers = {
		line = Color3.fromHex("#CFEEE6"),
		keep = true,
		-- puffed up (0 to STEPS), tail, fin, blink
		frame = function(i, t, s)
			local full = if s.scared then 1 else math.clamp(s.climb * 1.2, 0, 1)
			return {
				round(full * STEPS),
				flag(math.sin(t * 5 + s.rush * 13 + i - 1) > 0),
				flag(math.sin(t * 6 + s.rush * 15 + i - 1) > 0),
				flag(blinks(t, i, 4.1)),
			}
		end,
		paint = paint,
		-- Lets go of its air and is gone.
		pop = function(g, i, a, _, loose, dot)
			if a > 0.93 then
				return
			end
			for n = 1, 3 do
				local late = a - 0.08 * n
				if late > 0 and a < 0.9 then
					local x, y = whizz(late, 1, i)
					dot(x, y, if n == 1 then 6 else 4, Color3.new(1, 1, 1))
				end
			end
			local flutter = flag(math.sin(a * 70) > 0)
			paint(g, i, { round(math.max(0, 0.6 - a) * 1.6 * STEPS), flutter, 1 - flutter, 0 }, {} :: Info)
			loose.x, loose.y = whizz(a, 1, i)
			loose.turn, loose.scale = math.deg(a * 13), 1 - a * 0.72
		end,
	}
end

-- Boo Crew: ghosts. Shy while the pet waits, loud when it flies.
do
	local HEX = {
		{ "#8fa0d8", "#b9c6f0", "#e6ecff", "#ffffff", "#ffffff" },
		{ "#4aa58c", "#74cfae", "#b0f2d3", "#e2fff0", "#ffffff" },
		{ "#7a5cc2", "#a283e6", "#cfb6ff", "#efe4ff", "#ffffff" },
	}
	local RAMPS, EDGES = {}, {}
	for i, r in HEX do
		RAMPS[i] = ramp(r[1], r[2], r[3], r[4], r[5])
		EDGES[i] = mix(r[1], DARK, 0.7)
	end
	local k, tongue = ink("#1e1836"), ink("#ff5f7e")
	local shyCheek, cheek = ink("#ff9fbe"), ink("#ffa9c4")
	local HEM = { 0, 1, 2, 1 }
	local IDLE, UP, SCARED, SHY = 0, 1, 2, 3
	local function sheet(g: buffer, i: number, wave: number, arms: number?, lifted: boolean)
		local r = RAMPS[i]
		for x = 9, 23 do
			local hem = 23 + HEM[(x + wave + (i - 1) * 3) % 4 + 1] - (if x < 11 or x > 21 then 1 else 0)
			local nx = (x + 0.5 - CX) / 7.5
			for y = 6, hem do
				local ny = if y < 16 then (y - 15) / 9.3 else 0
				if nx * nx + ny * ny <= 1 then
					local tone = lit(nx * 0.95, if y < 16 then ny * 0.95 else 0.2)
					put(g, x, y, r[math.max(1, tone - (if y > 21 then 1 else 0))])
				end
			end
		end
		if arms then
			for _, side in { -1, 1 } do
				local x = if side < 0 then 6 else 24
				local c = r[if side < 0 then 4 else 2]
				rect(g, x, arms, 3, 3, c)
				rect(g, x + side, arms + (if lifted then -1 else 0), 2, 2, c)
			end
		end
		outline(g, EDGES[i])
	end
	sets.BooCrew = {
		line = Color3.fromHex("#CFD8FF"),
		keep = true,
		-- mood, hem, arms, look, blink
		frame = function(i, t, s)
			local up = s.climb > 0.3
			local mood = if up
				then UP
				elseif s.scared then SCARED
				elseif (t + (i - 1) * 2.6) % 7.8 < 1.5 then SHY
				else IDLE
			local wave = math.floor(t * 5) % 4
			if mood == SHY then
				return { mood, wave, 0, 0, 0 }
			end
			local arms = if up
				then round(11 + math.sin(t * 9) * 0.6)
				else 18 + round(math.sin(t * 2 + i - 1) * 0.6)
			if mood ~= IDLE then
				return { mood, wave, arms, 0, 0 }
			end
			return { mood, wave, arms, round(math.sin(t * 0.8 + i - 1) * 1.4), flag(blinks(t, i, 3.7)) }
		end,
		paint = function(g, i, p)
			local mood, look = p[1], p[4]
			sheet(g, i, p[2], if mood == SHY then nil else p[3], mood == UP)
			if mood == SHY then
				for n = 0, W * H - 1 do
					local c = buffer.readu16(g, n * 2)
					if c ~= 0 then
						buffer.writeu16(g, n * 2, c + FAINT)
					end
				end
				rect(g, 11, 14, 3, 1, k)
				rect(g, 18, 14, 3, 1, k)
				rect(g, 15, 18, 3, 1, k)
				rect(g, 10, 16, 2, 1, shyCheek)
				rect(g, 21, 16, 2, 1, shyCheek)
				return
			elseif mood == UP then
				rect(g, 11, 11, 3, 4, k)
				rect(g, 19, 11, 3, 4, k)
				put(g, 12, 12, WHITE)
				put(g, 20, 12, WHITE)
				rect(g, 13, 17, 7, 3, k)
				rect(g, 14, 20, 5, 1, k)
				rect(g, 15, 19, 3, 3, tongue)
			elseif mood == SCARED then
				rect(g, 11, 12, 3, 4, k)
				rect(g, 19, 12, 3, 4, k)
				put(g, 12, 13, WHITE)
				put(g, 20, 13, WHITE)
				rect(g, 15, 18, 3, 3, k)
				return
			else
				if p[5] == 1 then
					rect(g, 12 + look, 14, 2, 1, k)
					rect(g, 19 + look, 14, 2, 1, k)
				else
					rect(g, 12 + look, 12, 2, 4, k)
					rect(g, 19 + look, 12, 2, 4, k)
					put(g, 12 + look, 12, WHITE)
					put(g, 19 + look, 12, WHITE)
				end
				if i == 1 then
					rect(g, 15 + look, 18, 3, 1, k)
				elseif i == 2 then
					rect(g, 15 + look, 18, 3, 2, k)
				else
					put(g, 14 + look, 18, k)
					rect(g, 15 + look, 19, 3, 1, k)
					put(g, 18 + look, 18, k)
					put(g, 16 + look, 20, tongue)
				end
			end
			rect(g, 10 + look, 16, 2, 1, cheek)
			rect(g, 21 + look, 16, 2, 1, cheek)
		end,
		-- The sheet fades and only the eyes stay, look around, and blink out.
		pop = function(g, i, a)
			if a < 0.3 then
				sheet(g, i, 0, nil, false)
				for n = 0, W * H - 1 do
					local c = buffer.readu16(g, n * 2)
					if c ~= 0 then
						-- First see-through, then in shreds.
						local x, y = n % W, n // W
						buffer.writeu16(g, n * 2, if a > 0.16 and (x + y) % 2 == 0 then 0 else c + FAINT)
					end
				end
			end
			if a < 0.9 and not (a > 0.55 and a < 0.62) then
				for _, x in { 11, 19 } do
					rect(g, x, 11, 4, 5, k)
					rect(g, x + 1, 12, 2, 3, WHITE)
					rect(g, x + (if a > 0.62 then 2 else 1), 13, 1, 2, k)
				end
			end
		end,
	}
end

-- Short Fuse: bombs whose fuse burns down with the answer clock.
do
	local RAMPS = {
		ramp("#0c0e1a", "#1b2036", "#2e3654", "#56618a", "#aeb9e0"),
		ramp("#5a0d1c", "#911a2b", "#cc2f3b", "#f5605f", "#ffc0b0"),
		ramp("#2b1259", "#4a2391", "#6d3ccb", "#9b70f0", "#ddc8ff"),
	}
	local BADGES = {
		{ ".wwwww.", "wwwwwww", "w..w..w", "w..w..w", "www.www", ".wwwww.", ".w.w.w." },
		{ "...ww", "..ww.", ".www.", "wwwww", ".www.", ".ww..", "ww..." },
		{ "...w...", "...w...", "wwwwwww", ".wwwww.", "..www..", ".ww.ww.", ".w...w." },
	}
	local FUSE = { 16, 6, 16, 5, 17, 4, 18, 3, 19, 3, 20, 3, 21, 4, 22, 5, 23, 5, 24, 4 }
	local SPARKS = {
		{ -2, 0, 2, 0, 0, -2, 0, 2 },
		{ -2, -2, 2, -2, 2, 2, -2, 2 },
		{ -3, 0, 0, -3, 3, 0, 0, -2 },
		{ 2, -3, -3, -1, 3, 1, -2, 2 },
	}
	local wood, woodLight = ink("#8a5a2b"), ink("#b57b3c")
	local steel, steelLight, steelDark = ink("#7f88a6"), ink("#c4cbe0"), ink("#4a5170")
	local rope, ropeLight, badge = ink("#d9b98a"), ink("#f3e2bd"), ink("#fff3dc")
	local gold, orange, pale = ink("#ffd23f"), ink("#ff8a2a"), ink("#fff3b8")
	local FIRE = { ink("#c2321a"), orange, gold, ink("#fffbe6") }
	local SOOT, ASH = Color3.fromHex("#5B5F78"), Color3.fromHex("#8A8FA8")
	sets.ShortFuse = {
		line = Color3.fromHex("#D9B98A"),
		tall = 14,
		keep = true,
		-- pieces of fuse left, spark
		frame = function(i, t, s)
			-- Without an answer clock it glows at full length.
			local left = if s.fuse then math.clamp(s.fuse, 0, 1) else 1
			return { math.max(1, math.ceil(left * 10 - 0.001)), math.floor(t * 12 + i - 1) % 4 }
		end,
		paint = function(g, i, p)
			local r, left, spark = RAMPS[i], p[1], p[2]
			rect(g, 15, 24, 3, 2, wood)
			rect(g, 14, 26, 5, 1, woodLight)
			ellipse(g, CX, 16.8, 7.6, 7.6, 0, function(nx, ny)
				return r[lit(nx, ny)]
			end)
			rect(g, 14, 7, 5, 1, steelLight)
			rect(g, 14, 8, 5, 1, steel)
			rect(g, 14, 9, 5, 1, steelDark)
			for n = 1, left do
				put(g, FUSE[n * 2 - 1], FUSE[n * 2], if n % 2 == 0 then rope else ropeLight)
			end
			outline(g, INK)
			stamp(g, 13, 14, BADGES[i], badge)
			rect(g, 11, 12, 2, 2, r[5])
			put(g, 11, 14, r[5])
			put(g, 13, 11, r[5])
			local x, y = FUSE[left * 2 - 1], FUSE[left * 2]
			rect(g, x - 1, y - 1, 3, 3, if spark % 2 == 1 then gold else orange)
			put(g, x, y, WHITE)
			local spray = SPARKS[spark + 1]
			for n = 1, 4 do
				put(g, x + spray[n * 2 - 1], y + spray[n * 2], if spark > 1 then orange else pale)
			end
		end,
		-- BOOM: a hard-edged star, then smoke.
		pop = function(g, i, a, _, _, dot)
			if a < 0.5 then
				local reach = out(math.min(1, a * 1.7)) * 17
				local shrink = if a < 0.3 then 1 else 1 - (a - 0.3) * 1.6
				for ring, c in FIRE do
					local radius = reach * (1 - (ring - 1) * 0.22) * shrink
					for y = 0, H - 1 do
						for x = 0, W - 1 do
							local dx, dy = x + 0.5 - CX, y + 0.5 - CY
							local far = dx * dx + dy * dy
							if far < radius * radius then
								local edge = radius
									* (0.78 + 0.22 * math.cos(math.atan2(dy, dx) * 8 + (ring - 1) * 0.5 + i))
								if far < edge * edge then
									put(g, x, y, if a < 0.1 then WHITE else c)
								end
							end
						end
					end
				end
			end
			if a > 0.22 then
				for n = 0, 7 do
					local q, d = n * math.pi / 4 + 0.3, 16 + a * 24
					local size = round((1 - a) * (5 + n * 3 % 5)) * 2 -- whole pixels, a different size each
					if size > 0 then
						dot(math.cos(q) * d, math.sin(q) * d - a * 14, size, if n % 2 == 0 then ASH else SOOT)
					end
				end
			end
		end,
	}
end

-- Loud Letters: foil letters that say how it went.
do
	local GLYPHS: { [string]: { string } } = {
		S = {
			"..#######..",
			".#########.",
			"###########",
			"####...####",
			"####.......",
			"########...",
			".#########.",
			"...########",
			".......####",
			"####...####",
			"###########",
			".#########.",
			"..#######..",
		},
		K = {
			"####...####",
			"####..#####",
			"####.#####.",
			"#########..",
			"########...",
			"#######....",
			"#######....",
			"########...",
			"#########..",
			"####.#####.",
			"####..#####",
			"####...####",
			"####...####",
		},
		Y = {
			"####...####",
			"####...####",
			"####...####",
			"#####.#####",
			".#########.",
			"..#######..",
			"...#####...",
			"...#####...",
			"...#####...",
			"...#####...",
			"...#####...",
			"...#####...",
			"...#####...",
		},
		W = {
			"####.....####",
			"####.....####",
			"####.....####",
			"####.###.####",
			"####.###.####",
			"####.###.####",
			"####.###.####",
			"#############",
			"#############",
			"#############",
			".#####.#####.",
			".####...####.",
			"..##.....##..",
		},
		O = {
			"..#######..",
			".#########.",
			"###########",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"###########",
			".#########.",
			"..#######..",
		},
		F = {
			"###########",
			"###########",
			"###########",
			"####.......",
			"####.......",
			"#########..",
			"#########..",
			"#########..",
			"####.......",
			"####.......",
			"####.......",
			"####.......",
			"####.......",
		},
		U = {
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"####...####",
			"###########",
			".#########.",
			"..#######..",
		},
		P = {
			"#########..",
			"##########.",
			"###########",
			"####...####",
			"####...####",
			"####...####",
			"###########",
			"##########.",
			"#########..",
			"####.......",
			"####.......",
			"####.......",
			"####.......",
		},
		N = {
			"####...####",
			"#####..####",
			"#####..####",
			"######.####",
			"######.####",
			"###########",
			"###########",
			"###########",
			"####.######",
			"####.######",
			"####..#####",
			"####..#####",
			"####...####",
		},
		["!"] = {
			".#####.",
			"#######",
			"#######",
			".#####.",
			".#####.",
			"..###..",
			"..###..",
			".......",
			".......",
			".......",
			".#####.",
			".#####.",
			"..###..",
		},
	}
	local FOIL = {
		ramp("#9c5a08", "#d98e14", "#ffc22e", "#ffe27a", "#ffffff"),
		ramp("#a31552", "#dd2f78", "#ff5fa0", "#ffa3c8", "#ffffff"),
		ramp("#0f5fa8", "#1f8fe0", "#46bbff", "#a1e0ff", "#ffffff"),
	}
	local FLIPS = 6
	local TOP = 8
	local raw = buffer.create(W * H * 2)
	local function letter(g: buffer, i: number, code: number, band: number)
		local rows = GLYPHS[string.char(code)] or GLYPHS.O
		local r = FOIL[i]
		local tall, wide = #rows, #rows[1]
		local left = math.floor(CX - wide / 2)
		local function on(x: number, y: number): boolean
			return y >= 0 and y < tall and x >= 0 and x < wide and rows[y + 1]:byte(x + 1) == 35
		end
		for y = -1, tall do
			for x = -1, wide do
				local l, e, u, d = on(x - 1, y), on(x + 1, y), on(x, y - 1), on(x, y + 1)
				if on(x, y) then
					local high, low = not l or not u, not e or not d
					local tone = if high and not low then 4 elseif low and not high then 2 else 3
					if not high and not low and not on(x - 1, y - 1) then
						tone = 4
					end
					local shine = x + y - band
					if shine >= 0 and shine < 2 then
						tone = 5
					elseif shine == 3 and tone < 4 then
						tone += 1
					end
					put(g, left + x, TOP + y, r[tone])
				elseif l or e or u or d then
					-- A puffy rim one pixel wider than the letter.
					put(g, left + x, TOP + y, if (e or d) and not l and not u then r[4] else r[1])
				end
			end
		end
	end
	-- The middle of the letter's foot, where the string is tied.
	local function foot(code: number): number
		local rows = GLYPHS[string.char(code)] or GLYPHS.O
		local last, wide = rows[#rows], #rows[1]
		local first, finish = 0, 0
		local from = 1
		while true do
			local a, b = last:find("#+", from)
			if not a or not b then
				break
			end
			if first == 0 or (a - 1 <= wide / 2 and b > wide / 2) then
				first, finish = a, b
			end
			from = b + 1
		end
		return math.floor(CX - wide / 2) + (first + finish) / 2 - 0.5
	end
	-- Squeezes the letter in `raw` towards its middle.
	local function squeeze(g: buffer, across: number, down: number, middle: number)
		for y = 0, H - 1 do
			local from = math.floor(middle + (y + 0.5 - middle) / down)
			for x = 0, W - 1 do
				local c = at(raw, math.floor(CX + (x + 0.5 - CX) / across), from)
				if c ~= 0 then
					put(g, x, y, c)
				end
			end
		end
	end
	sets.LoudLetters = {
		line = Color3.fromHex("#FFF3DC"),
		keep = true,
		-- letter, shine, turn (FLIPS faces the player)
		frame = function(i, t, s)
			local shine = math.floor((t * 9 + (i - 1) * 9) % 46) - 8
			local turn = math.clamp(round(s.flip * FLIPS), 1, FLIPS)
			local count = #s.word
			return {
				s.word:byte((i - 1) % count + 1),
				if turn < FLIPS then 26 else math.min(shine, 26),
				turn,
			}
		end,
		paint = function(g, i, p, info)
			local across = p[3] / FLIPS
			if across >= 1 then
				letter(g, i, p[1], p[2])
			else
				buffer.fill(raw, 0, 0)
				letter(raw, i, p[1], p[2])
				squeeze(g, across, 1, CY)
			end
			info.tie = math.floor(CX + (foot(p[1]) - CX) * across)
			rect(g, info.tie :: number, TOP + 13, 1, 5, FOIL[i][2])
			outline(g, INK)
		end,
		-- Crumples and drops.
		pop = function(g, i, a, last, loose)
			buffer.fill(raw, 0, 0)
			letter(raw, i, last[1], 26)
			squeeze(g, 1 - 0.35 * a, 1 - 0.62 * out(a), TOP + 6.5)
			outline(g, INK)
			loose.x, loose.y = math.sin(a * 30) * 3 * (1 - a), a * a * 80
			loose.turn = math.deg((i - 2) * 0.6 * a + 0.3 * a)
			loose.scale = if a > 0.75 then (1 - a) / 0.25 else 1
		end,
	}
end

-- Twisties: twisted balloon toys. The dog runs, the flower spins, the sword is a sword.
do
	type Rubber = { ramp: { number }, edge: number }
	local function rubber(a: string, b: string, c: string, d: string, e: string): Rubber
		return { ramp = ramp(a, b, c, d, e), edge = mix(a, DARK, 0.62) }
	end
	local BLUE = rubber("#1c4fae", "#2f77e0", "#4f9dff", "#93c8ff", "#eaf6ff")
	local PINK = rubber("#ad2a63", "#e14283", "#ff6ea6", "#ffabc9", "#fff0f6")
	local GREEN = rubber("#1c7a3c", "#2fa655", "#55d077", "#9defa9", "#efffef")
	local GOLD = rubber("#b8650f", "#e39320", "#ffc53d", "#ffe07a", "#fffbe0")
	local RED = rubber("#9a1c2c", "#cf3040", "#f7505c", "#ff929a", "#ffeaea")
	-- One twist of the balloon: an ellipse with its own dark edge, laid over the twists before it.
	local function twist(
		g: buffer,
		cx: number,
		cy: number,
		rx: number,
		ry: number,
		paint: Rubber,
		turn: number?
	)
		local cos, sin = math.cos(turn or 0), math.sin(turn or 0)
		local function place(x: number, y: number): (number, number)
			local dx, dy = x + 0.5 - cx, y + 0.5 - cy
			return (dx * cos + dy * sin) / rx, (dy * cos - dx * sin) / ry
		end
		local function inside(x: number, y: number): boolean
			local nx, ny = place(x, y)
			return nx * nx + ny * ny <= 1
		end
		local reach = math.max(rx, ry) + 2
		for y = math.floor(cy - reach), math.floor(cy + reach) do
			for x = math.floor(cx - reach), math.floor(cx + reach) do
				local nx, ny = place(x, y)
				if nx * nx + ny * ny <= 1 then
					put(g, x, y, paint.ramp[lit(nx, ny)])
				elseif inside(x - 1, y) or inside(x + 1, y) or inside(x, y - 1) or inside(x, y + 1) then
					put(g, x, y, paint.edge)
				end
			end
		end
		local hx, hy = -rx * (if rx > ry then 0.35 else 0.4), -ry * 0.45
		put(g, cx + hx * cos - hy * sin, cy + hx * sin + hy * cos, paint.ramp[5])
	end
	local STRIDE, WAG, TURNS = 4, 3, 96
	local paint: Paint = function(g, i, p, info)
		if i == 1 then
			local a, wag = p[1] / STRIDE * 2.2, p[2] / WAG * 0.35
			local tail = -(0.5 + wag)
			twist(g, 8.6 + 3.2 * math.sin(tail), 14.6 - 3.2 * math.cos(tail), 1.8, 3.4, BLUE, tail)
			twist(g, 9.6 + a * 0.6, 21, 1.9, 3.5, BLUE, -a * 0.14)
			twist(g, 20.2 - a * 0.6, 21, 1.9, 3.5, BLUE, a * 0.14)
			twist(g, 14.3, 16.2, 5.4, 2.6, BLUE)
			twist(g, 12 - a * 0.6, 21.4, 2, 3.7, BLUE, a * 0.14)
			twist(g, 22.6 + a * 0.6, 21.4, 2, 3.7, BLUE, -a * 0.14)
			twist(g, 20.8, 12, 2, 3.2, BLUE, 0.12)
			twist(g, 19 - wag, 6.4, 1.8, 3.3, BLUE, -0.5)
			twist(g, 21.6 - wag, 5.8, 1.8, 3.4, BLUE, -0.1)
			twist(g, 25, 9.4, 3.7, 2.3, BLUE, 0.08)
			rect(g, 28, 8, 2, 2, INK)
			rect(g, 22, 8, 1, 2, INK)
			info.tie, info.low = 14, 18
		elseif i == 2 then
			local x, y, spin = 16.5, 12.3, p[1] / TURNS * math.pi * 2
			twist(g, 16.5, 22.6, 1.6, 4.8, GREEN)
			twist(g, 12.8, 23.2, 3.2, 1.7, GREEN, 0.45)
			twist(g, 20.2, 21.8, 3.2, 1.7, GREEN, -0.45)
			for n = 0, 5 do
				local a = n / 6 * math.pi * 2 + spin
				twist(g, x + math.cos(a) * 5.3, y + math.sin(a) * 5.3, 3.2, 2.7, PINK, a)
			end
			twist(g, x, y, 2.9, 2.9, GOLD)
		else
			twist(g, 16.5, 9.6, 2.5, 8.6, RED)
			twist(g, 16.5, 24.5, 1.8, 3.4, GOLD)
			twist(g, 12, 19.6, 3.7, 1.9, GOLD, -0.18)
			twist(g, 21, 19.6, 3.7, 1.9, GOLD, 0.18)
			twist(g, 16.5, 19.4, 1.9, 1.9, GOLD)
		end
	end
	sets.Twisties = {
		line = Color3.fromHex("#F2F2FF"),
		tall = 10,
		gap = 48,
		keep = true,
		-- the dog: legs and tail; the flower: how far round it is
		frame = function(i, t, s)
			if i == 1 then
				return {
					if s.climb > 0.2 then round(math.sin(t * 3 + s.rush * 13) * STRIDE) else 0,
					round(math.sin(t * 5 + s.rush * 6) * WAG),
				}
			elseif i == 2 then
				return { round((t * 0.25 + s.rush * 3) / (math.pi * 2) * TURNS) % TURNS }
			end
			return {}
		end,
		paint = paint,
		-- Untwists and whizzes away, the other way round than the Puffers; the dog runs on.
		pop = function(g, i, a, last, loose)
			if a > 0.93 then
				return
			end
			local params = if i == 1 then { round(math.sin(a * 40) * STRIDE), last[2] } else last
			paint(g, i, params, {} :: Info)
			loose.x, loose.y = whizz(a, -1, i)
			loose.turn, loose.scale = -math.deg(a * 13), 1 - a * 0.72
		end,
	}
end

-- Fish Bubbles: water balloons with somebody inside.
do
	type Fish = { wide: number, cells: { { number } } }
	-- Row 2 and 6 lose their first pixel on every other beat: that is the tail swishing.
	local function fish(rows: { string }, colors: { [string]: string }): Fish
		local cells = {}
		for y, row in rows do
			for x = 1, #row do
				local color = colors[row:sub(x, x)]
				if color then
					table.insert(cells, { x - 1, y - 1, ink(color) })
				end
			end
		end
		return { wide = #rows[1], cells = cells }
	end
	local FISH = {
		fish({
			"...aaa....",
			"t.abbbba..",
			"ttabbwkba.",
			"tabbbbbbbo",
			"ttabbbbba.",
			"t..aabba..",
			"....aa....",
		}, { a = "#d9480f", b = "#ff8a2a", w = "#ffffff", k = DARK, t = "#ffb95e", o = "#d9480f" }),
		fish({
			"....yy....",
			"t.abbbba..",
			"tabcbbwka.",
			"ttcccbbbbo",
			"tabcbbbba.",
			"t.abbbba..",
			"....yy....",
		}, {
			a = "#1a3f9e",
			b = "#3f7df0",
			c = "#152a63",
			w = "#ffffff",
			k = DARK,
			t = "#ffd23f",
			y = "#ffd23f",
			o = "#1a3f9e",
		}),
		-- An axolotl looks at you, so it never turns around.
		fish({
			".g......g.",
			"gg.bbbb.gg",
			"g.bbbbbb.g",
			".gbkbbkbg.",
			"g.bbmmbb.g",
			"...bbbb...",
			"..b.bb.b..",
		}, { b = "#ffb3cf", g = "#e0407c", k = DARK, m = "#c23a6a" }),
	}
	local KNOT = ramp("#3f8fb5", "#66b7d6", "#9fe0f2", "#d6f7ff", "#ffffff")
	local AIR, FOAM = ink("#d6f6ff") + FAINT, ink("#e4fbff")
	local DEEP, SIDE, LOW, WATER = ink("#1f86c9"), ink("#3aa9e4"), ink("#3fb2ea"), ink("#5cc9f5")
	local EDGE, RIM, GLOW = ink("#1d4a6e"), ink("#e9fbff"), ink("#bfeeff")
	local DROPS = { Color3.fromHex("#5CC9F5"), Color3.fromHex("#E4FBFF"), Color3.fromHex("#3AA9E4") }
	sets.FishBubbles = {
		line = Color3.fromHex("#D6F7FF"),
		behind = true,
		keep = false,
		frame = function(_, t, s)
			return { t, s.climb, s.rush }
		end,
		paint = function(g, i, p)
			local t, climb, rush = p[1], p[2], p[3]
			knot(g, KNOT)
			local slosh = math.sin(t * 2.6 + i - 1) * (1.1 + climb * 1.6)
			local level = 11 - climb * 1.5
			ellipse(g, CX, CY, 7.5, 8.6, 0.18, function(nx, ny, x, y)
				local top = level + (x - CX) / 7 * slosh + math.sin(x * 0.9 + t * 5) * 0.35
				if y < top then
					return AIR
				elseif y < top + 1 then
					return FOAM
				elseif y > 21 or (nx > 0.72 and ny > 0) then
					return DEEP
				elseif nx * nx + ny * ny > 0.74 then
					return SIDE
				end
				return if y > 17 then LOW else WATER
			end)
			for n = 0, 2 do
				local rise = (t * (0.5 + n * 0.13) + rush + n * 0.37) % 1
				local x, y = 12 + n * 4 + round(math.sin(t * 3 + n) * 0.7), round(23 - rise * 11)
				if y > level + 1 and at(g, x, y) ~= 0 then
					put(g, x, y, FOAM)
				end
			end
			local swim = t * 0.55 + (i - 1) * 1.7
			local who = FISH[i]
			local left = round(11.5 + math.sin(swim) * 1.6)
			local top = round(14.5 + math.sin(t * 1.7 + i - 1) * 0.9 + climb * 0.6)
			local back, swish = i < 3 and math.cos(swim) <= 0, i < 3 and math.floor(t * 6) % 2 == 1
			for _, cell in who.cells do
				if not (swish and cell[1] == 0 and (cell[2] == 1 or cell[2] == 5)) then
					local x, y = left + (if back then who.wide - 1 - cell[1] else cell[1]), top + cell[2]
					if at(g, x, y) ~= 0 then
						put(g, x, y, cell[3])
					end
				end
			end
			outline(g, EDGE)
			rect(g, 11, 9, 1, 4, RIM)
			rect(g, 12, 8, 2, 1, RIM)
			put(g, 11, 14, RIM)
			put(g, 21, 20, GLOW)
			put(g, 20, 21, GLOW)
		end,
		-- Splash: the water falls, and the fish jumps out of it.
		pop = function(g, i, a, _, loose, dot)
			if a < 0.85 then
				local far = out(a)
				for n = 0, 15 do
					local q = n / 16 * math.pi * 2
					local reach = 20 + (n * 7 + i * 5) % 16 / 16 * 22
					dot(
						math.cos(q) * reach * far,
						math.sin(q) * reach * 0.7 * far - 14 * a + 80 * a * a,
						if n % 4 == 0 then 2 else 4,
						DROPS[n % 3 + 1]
					)
				end
			end
			for _, cell in FISH[i].cells do
				-- Its edge closes over the corners too, or thin gills would leave it dotted.
				rect(g, 11 + cell[1], 12 + cell[2], 3, 3, INK)
			end
			for _, cell in FISH[i].cells do
				put(g, 12 + cell[1], 13 + cell[2], cell[3])
			end
			loose.x, loose.y = a * 16, -54 * a + 110 * a * a
			loose.turn = math.deg(a * 5)
			loose.scale = if a > 0.85 then (1 - a) / 0.15 else 1
		end,
	}
end

-- Pocket Planets: they really turn, and spin up on a climb.
do
	local MIDDLE = 15.5
	local RADIUS = { 6.4, 7.5, 6.6 }
	local SAND = {
		ramp("#8a4a1c", "#b8702c", "#e8a850", "#ffd68a", "#fff3c8"),
		ramp("#94551f", "#cf8a3a", "#f7c56e", "#ffe3a0", "#fff8dc"),
		ramp("#7a3d1c", "#a55c2a", "#d58f4a", "#f5c077", "#ffe9b8"),
	}
	local CLOUD = ramp("#8fb0d8", "#c4dcf5", "#ffffff", "#ffffff", "#ffffff")
	local ICE = ramp("#a9c4e6", "#d9ecff", "#ffffff", "#ffffff", "#ffffff")
	local LAND = ramp("#1a6a3c", "#2f9a48", "#5cc957", "#a4ee7c", "#e4ffc0")
	local SEA = ramp("#153a94", "#2360cf", "#3f90f5", "#7cc4ff", "#d6f1ff")
	local LAVA = ramp("#ff5a1f", "#ff8a2a", "#ffc23f", "#ffe98a", "#ffffff")
	local CRUST = ramp("#8a1a10", "#c2321a", "#e8542a", "#ff8a4a", "#ffc79a")
	local ROCK = ramp("#1f0f1c", "#3a1a2c", "#5a2a3c", "#7d4152", "#a8697a")
	local MOON = ramp("#6b6f8f", "#9498b8", "#cfd3ea", "#f2f4ff", "#ffffff")
	local peg, pegLight, pegDark = ink("#8a8fb0"), ink("#c4cbe0"), ink("#7f88a6")
	-- What the ground is at this longitude and latitude.
	local GROUND: { (lo: number, la: number) -> { number } } = {
		function(lo, la)
			local band = math.sin(la * 9 + math.sin(lo * 2) * 0.35)
			return SAND[if band > 0.55 then 1 elseif band > -0.2 then 2 else 3]
		end,
		function(lo, la)
			if math.sin(lo * 3 + la * 5 + 1) + math.sin(lo * 5.1 - la * 3 + 2.2) > 1.25 then
				return CLOUD
			elseif math.abs(la) > 1.12 then
				return ICE
			end
			local height = math.sin(lo * 2 + 0.6)
				+ math.sin(lo * 3.3 + la * 4) * 0.8
				+ math.sin(la * 3.7 - lo) * 0.6
			return if height > 0.35 then LAND else SEA
		end,
		function(lo, la)
			local heat = math.abs(math.sin(lo * 2.6 + math.sin(la * 4) * 1.1)) * 0.8
				+ math.abs(math.sin(la * 4.2 + math.sin(lo * 3) * 1.2)) * 0.7
			return if heat < 0.56 then LAVA elseif heat < 0.74 then CRUST else ROCK
		end,
	}
	-- Every pixel of a globe, worked out once: where it is, its longitude and latitude, and its light.
	local globes = {}
	for i, radius in RADIUS do
		local cells = {}
		for y = 0, H - 1 do
			for x = 0, W - 1 do
				local nx, ny = (x + 0.5 - CX) / radius, (y + 0.5 - MIDDLE) / radius
				if nx * nx + ny * ny <= 1 then
					local across = math.sqrt(math.max(0.02, 1 - ny * ny))
					table.insert(
						cells,
						{ x, y, math.asin(math.clamp(nx / across, -1, 1)), math.asin(ny), lit(nx, ny) }
					)
				end
			end
		end
		globes[i] = cells
	end
	-- The ring, once: its far half and its near half. The outer bands carry a glint that runs round.
	local BANDS = {
		{ 12.2, ink("#c98a4a") },
		{ 11, ink("#ffe3a0") },
		{ 10, ink("#e8a850") },
		{ 8.6, ink("#a8683a") },
	}
	local halves: { { { number } } } = { {}, {} }
	for half, cells in halves do
		local placed: { [number]: { number } } = {}
		for n = 0, 149 do
			local a = n / 150 * math.pi * 2
			if (math.sin(a) > 0) == (half == 2) then
				for _, band in BANDS do
					local x, y = math.cos(a) * band[1], math.sin(a) * band[1] * 0.26
					local cx = math.floor(CX + x * math.cos(-0.34) - y * math.sin(-0.34))
					local cy = math.floor(MIDDLE + x * math.sin(-0.34) + y * math.cos(-0.34))
					placed[cy * W + cx] = { cx, cy, band[2], if band[1] > 10.5 then n else -1 }
				end
			end
		end
		for _, cell in placed do
			table.insert(cells, cell)
		end
	end
	local layer = buffer.create(W * H * 2)
	-- Closes the layer with a dark edge and lays it over the picture.
	local function lay(g: buffer)
		outline(layer, INK)
		for n = 0, W * H - 1 do
			local c = buffer.readu16(layer, n * 2)
			if c ~= 0 then
				buffer.writeu16(g, n * 2, c)
			end
		end
		buffer.fill(layer, 0, 0)
	end
	local function ring(half: number, spin: number)
		local glint = math.floor(spin * 20)
		for _, cell in halves[half] do
			local shines = cell[4] >= 0 and (cell[4] + glint) % 31 < 3
			put(layer, cell[1], cell[2], if shines then WHITE else cell[3])
		end
	end
	local function moon(orbit: number)
		ellipse(
			layer,
			CX + math.cos(orbit) * 11,
			MIDDLE - 1 + math.sin(orbit) * 3.4,
			1.9,
			1.9,
			0,
			function(nx, ny)
				return MOON[lit(nx, ny)]
			end
		)
	end
	local paint: Paint = function(g, i, p, _)
		local spin, orbit = p[1], p[2]
		if i == 1 then
			ring(1, spin)
			lay(g)
		elseif i == 3 and math.sin(orbit) < 0 then
			moon(orbit)
			lay(g)
		end
		local ground = GROUND[i]
		for _, cell in globes[i] do
			put(layer, cell[1], cell[2], ground(cell[3] + spin, cell[4])[cell[5]])
		end
		local foot = MIDDLE + RADIUS[i]
		rect(layer, 16, foot - 0.5, 1, 2, peg)
		rect(layer, 15, foot + 1.4, 3, 2, pegLight)
		rect(layer, 15, foot + 2.4, 3, 1, pegDark)
		lay(g)
		if i == 1 then
			ring(2, spin)
			lay(g)
		elseif i == 3 and math.sin(orbit) >= 0 then
			moon(orbit)
			lay(g)
		end
	end
	local VOID, HALO, DISK = ink("#07040f"), ink("#ffd98a"), ink("#c58bff")
	local SPARK, WAVE = Color3.new(1, 1, 1), Color3.fromHex("#C58BFF")
	local whole = buffer.create(W * H * 2)
	sets.PocketPlanets = {
		line = Color3.fromHex("#C4CBE0"),
		gap = 48,
		keep = false,
		-- how far it has turned, where the moon is
		frame = function(i, t, s)
			return { (t * 0.55 + s.rush * 3.2) * (if i == 2 then -1 else 1), t * 1.6 + s.rush * 5 }
		end,
		paint = paint,
		-- A black hole opens inside it, swallows it, and closes.
		pop = function(g, i, a, last, _, dot)
			local u = math.min(1, a / 0.45)
			if u < 1 then
				buffer.fill(whole, 0, 0)
				paint(whole, i, last, {} :: Info)
				local turn, size = -u * u * 7, 1 - u * 0.92
				local cos, sin = math.cos(turn) / size, math.sin(turn) / size
				for y = 0, H - 1 do
					for x = 0, W - 1 do
						local dx, dy = x + 0.5 - CX, y + 0.5 - CY
						local c = at(
							whole,
							math.floor(CX + dx * cos - dy * sin),
							math.floor(CY + dx * sin + dy * cos)
						)
						if c ~= 0 then
							put(g, x, y, c)
						end
					end
				end
			end
			local radius = if a < 0.45 then u * 9 else 9 * (1 - ease(math.clamp((a - 0.6) / 0.25, 0, 1)))
			if radius > 0.5 then
				for y = 0, H - 1 do
					for x = 0, W - 1 do
						local dx, dy = (x + 0.5 - CX) * 2, (y + 0.5 - CY) * 2
						local far, flat = math.sqrt(dx * dx + dy * dy), math.sqrt(dx * dx + dy * dy * 10.24)
						if far < radius then
							put(g, x, y, VOID)
						elseif far < radius + 2.2 then
							put(g, x, y, HALO)
						elseif flat < radius * 2.5 and flat > radius * 1.8 then
							put(g, x, y, DISK)
						end
					end
				end
			end
			if a < 0.5 then
				for n = 0, 9 do
					local q, d = n * math.pi / 5 + a * 9, 40 * (1 - u)
					dot(math.cos(q) * d, math.sin(q) * d, 2, SPARK)
				end
			elseif a > 0.82 then
				local reach = (a - 0.82) / 0.18 * 40
				for n = 0, 19 do
					local q = n * math.pi / 10
					dot(math.cos(q) * reach, math.sin(q) * reach * 0.5, 2, WAVE)
				end
			end
		end,
	}
end

-- Holes in the Sky: windows into space. The same sky, with one whale in it, runs behind all three.
do
	local KNOT = ramp("#5a3fc0", "#8f6cf2", "#c8a8ff", "#f2e6ff", "#ffffff")
	local RIM = { ink("#7fe8ff"), ink("#c8a8ff"), ink("#ff9ae0") }
	local EDGE = ink("#120d33")
	local DUST = {
		ink("#140f42"),
		ink("#261a6b"),
		ink("#43249a"),
		ink("#7a35c4"),
		ink("#c04bd8"),
		ink("#ff7ad0"),
	}
	local STAR, back, side, belly, eye =
		ink("#ffd9f5"), ink("#d8fbff"), ink("#6fdcff"), ink("#39b7ee"), ink("#0e1440")
	local WHALE = {
		{
			"bb.bb.........",
			".bbb....bbbbb.",
			"..bb..bbbbbbbb",
			"..bbbbbbbbbbbb",
			"...bbbbbbbbebb",
			"....bbbbbbbbbb",
			".....wwbwwwww.",
			"......bb......",
		},
		{
			".......bbbbb..",
			"bbbb..bbbbbbbb",
			"..bbbbbbbbbbbb",
			"...bbbbbbbbebb",
			"....bbbbbbbbbb",
			".....wwbwwwww.",
			".......bb.....",
			"..............",
		},
	}
	-- Stars (0 none, 1 dim, 2 bright) and the grain of the dust, laid out once and repeated.
	local FIELD = 128
	local stars, grain = buffer.create(FIELD * FIELD), buffer.create(FIELD * FIELD)
	local seed = 12
	local function roll(): number
		seed = seed * 48271 % 2147483647
		return seed / 2147483647
	end
	for n = 0, FIELD * FIELD - 1 do
		local star = roll()
		buffer.writeu8(stars, n, if star > 0.99 then 2 elseif star > 0.972 then 1 else 0)
		buffer.writeu8(grain, n, math.floor(roll() * 255))
	end
	-- The window: 1 glass, 2 its rim.
	local window = buffer.create(W * H * 2)
	ellipse(window, CX, CY, 7.5, 8.6, 0.18, function()
		return 1
	end)
	local rims = {}
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			if
				at(window, x, y) == 1
				and (
					at(window, x - 1, y) == 0
					or at(window, x + 1, y) == 0
					or at(window, x, y - 1) == 0
					or at(window, x, y + 1) == 0
				)
			then
				table.insert(rims, y * W + x)
			end
		end
	end
	for _, n in rims do
		buffer.writeu16(window, n * 2, 2)
	end
	local function frame(_: number, t: number, s: Moment): { number }
		return { t, round(s.x / 2), round((s.y + 69) / 2), flag(s.climb > 0.25), s.rush }
	end
	local paint: Paint = function(g, i, p, _)
		local t, ox, oy, fast, rush = p[1], p[2], p[3], p[4] == 1, p[5]
		knot(g, KNOT)
		-- The whale swims in an arc, through the middle of each window.
		local wx = (t * 6) % 86 - 43
		local wy = round(-7.5 * math.max(0, 1 - ((wx + 7) / 19) ^ 2) + math.sin(t * 1.3) * 0.8)
		local whale = WHALE[math.floor(t * 2) % 2 + 1]
		local fall = math.floor(t * 2 + rush * 70)
		-- Now and then a shooting star.
		local dash = (t * 0.42) % 4
		local head = dash * 110 - 50
		for y = 7, 25 do
			local Y = y - 16 + oy
			local row = whale[math.floor(Y - wy + 4) + 1]
			local above = whale[math.floor(Y - wy + 4)]
			for x = 9, 23 do
				local glass = buffer.readu16(window, (y * W + x) * 2)
				if glass == 2 then
					put(g, x, y, RIM[(math.floor((x + y) / 7 + t * 2.2) + i - 1) % 3 + 1])
				elseif glass == 1 then
					local X = x - 16 + ox
					local n = math.floor(X - wx) + 1
					local fish = if row and n >= 1 then row:byte(n) else nil
					local c
					if fish == 98 then
						local over = if above then above:byte(n) else nil
						c = if over == nil or over == 46 then back elseif Y - wy + 4 >= 5 then belly else side
					elseif fish == 119 then
						c = WHITE
					elseif fish == 101 then
						c = eye
					else
						local column = (X + 512) % FIELD
						local star = buffer.readu8(
							stars,
							((if fast then (Y - fall) // 6 else Y - fall) % FIELD) * FIELD + column
						)
						if star > 0 then
							c = if star == 2 then WHITE else STAR
						else
							local dust = math.sin(X * 0.13 + Y * 0.09 + t * 0.25)
								+ math.sin(X * 0.07 - Y * 0.17 + 1.7 - t * 0.18)
								+ 0.6 * math.sin((X + Y) * 0.21 + t * 0.3)
								+ (buffer.readu8(grain, ((Y + 512) % FIELD) * FIELD + column) / 255 - 0.5)
									* 0.28
							c = DUST[if dust > 1.45
								then 6
								elseif dust > 0.95 then 5
								elseif dust > 0.4 then 4
								elseif dust > -0.3 then 3
								elseif dust > -1.05 then 2
								else 1]
						end
					end
					if not fast and dash < 1 then
						local d = X - head
						if d <= 0 and d > -9 and math.abs(Y - (-6 + (head + 50) * 0.09) - d * 0.09) < 0.7 then
							c = if d > -2 then WHITE else RIM[1]
						end
					end
					put(g, x, y, c)
				end
			end
		end
		outline(g, EDGE)
	end
	local GLINT = Color3.new(1, 1, 1)
	sets.SkyHoles = {
		line = Color3.fromHex("#C8A8FF"),
		upright = true,
		keep = false,
		frame = frame,
		paint = paint,
		-- The window closes to a line, and the line to a glint.
		pop = function(g, i, a, last, _, dot)
			local u = math.min(1, a / 0.5)
			if u < 1 then
				paint(g, i, last, {} :: Info)
				local half = math.max(0.5, 11 * (1 - ease(u)))
				for y = 0, H - 1 do
					if math.abs(y + 0.5 - CY) > half then
						buffer.fill(g, y * W * 2, 0, W * 2)
					end
				end
				if u > 0.35 then
					local wide = round((10 + math.min(1, u * 2) * 8) * (1 - u * 0.4) / 2)
					rect(g, 16 - wide, 16, wide * 2 + 1, 1, WHITE)
				end
			else
				local reach = round(5 * (1 - (a - 0.5) / 0.5))
				rect(g, 16 - reach, 16, reach * 2 + 1, 1, WHITE)
				rect(g, 16, 16 - reach, 1, reach * 2 + 1, WHITE)
				if reach > 3 then
					dot(-8, -8, 2, GLINT)
					dot(8, 8, 2, GLINT)
				end
			end
		end,
	}
end

function BalloonArt.popSeconds(id: string): number
	local set = sets[id]
	return set and set.seconds or POP_SECONDS
end

-- What Loud Letters say with this many balloons left: waiting, after a good answer, and while one pops.
function BalloonArt.word(count: number, mood: "idle" | "good" | "lost"): string
	if mood == "lost" then
		return if count >= 3 then "OOF" elseif count == 2 then "NO" else "!"
	elseif mood == "good" then
		return if count >= 3 then "WOW" elseif count == 2 then "YO" else "!"
	end
	return if count >= 3 then "SKY" elseif count == 2 then "UP" else "!"
end

return BalloonArt
