--!strict
-- What happens in every emote. Times are seconds since the button was pressed, lengths are the props' own units (a cell
-- is two of them), measured from the middle of the pet. The pet itself never changes its size to fit a prop.

local EmoteArt = require(script.Parent.EmoteArt)
local EmotePen = require(script.Parent.EmotePen)

type Pen = EmotePen.Pen

export type Pose = {
	x: number,
	y: number,
	turn: number, -- radians
	scale: number,
	lift: number, -- how far the balloons stand up out of the way
	cut: number?, -- nothing of the pet shows below this line
}
-- A pet as the emote sees it, after its pose.
export type Pet = {
	eyes: { Vector2 },
	mid: Vector2, -- between the eyes
	gap: number, -- cells between them, 0 when one shows
	tilt: number,
	nose: Vector2,
	top: Vector2,
	lean: number, -- of the top of the head
	facing: number, -- the side the nose is on
	noseX: number, -- at rest
	wide: number,
	half: number,
	up: number,
	low: number,
	zoom: number,
	tub: { x: number, rim: number, half: number, cut: boolean },
	pose: Pose,
}
export type Scene = {
	side: number, -- 1 when the other pet stands to the right
	score: number,
	apart: number, -- to the other pet's middle
	reach: number, -- half of the other pet
	target: () -> Vector2, -- the other pet's face
	rise: number, -- how much lower the other pet stands
	ground: number?, -- how far under the pet's middle it stands on something
}
type Draw = (pen: Pen, t: number, a: Pet, e: Scene) -> ()
export type Act = {
	seconds: number,
	still: number, -- the moment shown under Reduce Motion
	hits: boolean?,
	-- When the parts that do not fit in the bath are away.
	tucks: ((t: number) -> boolean)?,
	pose: (t: number, p: Pose, a: Pet, e: Scene) -> (),
	back: Draw?,
	front: Draw,
	-- The pet that is hit.
	reactPose: ((t: number, p: Pose, b: Pet, e: Scene) -> ())?,
	react: Draw?,
}

local sin, cos, abs, floor, max, min, clamp, round =
	math.sin, math.cos, math.abs, math.floor, math.max, math.min, math.clamp, math.round

local function seg(t: number, a: number, b: number): number
	return clamp((t - a) / (b - a), 0, 1)
end
local function ease(u: number): number
	return u * u * (3 - 2 * u)
end
local function out(u: number): number
	return 1 - (1 - u) * (1 - u)
end
-- In with a small overshoot.
local function pop(u: number): number
	if u <= 0 then
		return 0
	elseif u >= 1 then
		return 1
	end
	u -= 1
	return u * u * (2.9 * u + 1.9) + 1
end
local function shown(t: number, from: number, till: number): number
	return pop(seg(t, from, from + 0.24)) * (1 - seg(t, till, till + 0.16) ^ 2)
end
local function step(t: number, rate: number): number
	return floor(t * rate)
end
local function beat(t: number, at: number, long: number): number
	local u = (t - at) / long
	return if u < 0 or u > 1 then 0 else sin(u * math.pi)
end
local function beats(t: number, list: { number }, long: number): number
	local sum = 0
	for _, at in list do
		sum += beat(t, at, long)
	end
	return sum
end
local function burst(pen: Pen, x: number, y: number, u: number, inks: { string }, n: number, r: number)
	if u <= 0 or u >= 1 then
		return
	end
	for k = 0, n - 1 do
		local a, d = k / n * 6.283 + 0.3, out(u) * r
		pen.dot(x + cos(a) * d, y + sin(a) * d, inks[k % #inks + 1], if u < 0.5 then 2 else 1)
	end
end
local function lines(pen: Pen, x: number, y: number, u: number, n: number, from: number, to: number)
	if u <= 0 or u >= 1 then
		return
	end
	for k = 0, n - 1 do
		local a = 0.4 + k / n * 6.283
		for d = 0, 3 do
			if d < 4 - u * 2 then
				local r = from + (to - from) * out(u) + d * 2
				pen.dot(x + cos(a) * r, y + sin(a) * r, "#ffffff", 1)
			end
		end
	end
end
local function onFace(pen: Pen, slot: string, a: Pet, picture: EmoteArt.Picture, dy: number, scale: number)
	pen.put(slot, picture, a.mid.X, a.mid.Y + dy, { turn = a.tilt, scale = scale * a.pose.scale })
end
local function glasses(kind: string, a: Pet): EmoteArt.Picture
	return EmoteArt.glasses(kind, a.gap, a.facing < 0)
end
-- How far a pet may lean: a big one would sweep across the screen.
local function calm(a: Pet): number
	return min(1, 34 / a.half)
end

local CLAPS = { 0.6, 1.45, 2.3, 3.15 }
local HONKS = { 0.45, 1.9, 2.5, 2.7 }
local PUMPS = { 0.3, 0.9, 1.5 }

local ACTS: { [string]: Act } = {}

local function word(text: string, till: number): Draw
	return function(pen, t, a)
		pen.put(
			"Bubble",
			EmoteArt.bubble(text),
			a.top.X - a.pose.x - 6,
			min(a.top.Y - a.pose.y, a.up) - 8,
			{ scale = shown(t, 0.03, till), ax = 0.82, ay = 1 }
		)
	end
end
ACTS.GG = {
	seconds = 1.9,
	still = 0.6,
	pose = function(t, p)
		local u = seg(t, 0.05, 1.25)
		p.y = -13 * abs(sin(u * math.pi * 2)) * (1 - 0.4 * u)
	end,
	front = word("GG", 1.6),
}
ACTS.Haha = {
	seconds = 2,
	still = 0.6,
	pose = function(t, p, a)
		local u = seg(t, 0.05, 0.2) * (1 - seg(t, 1.3, 1.6))
		p.y = -4 * abs(sin(t * 13)) * u
		p.turn = (-0.12 * u + 0.03 * sin(t * 26) * u) * calm(a)
	end,
	front = word("HAHA", 1.7),
}
ACTS.Nice = {
	seconds = 1.9,
	still = 0.6,
	pose = function(t, p, a)
		local nod = beat(t, 0.15, 0.4) + beat(t, 0.6, 0.4)
		p.y, p.turn = 4 * nod, 0.09 * nod * calm(a)
	end,
	front = word("NICE", 1.6),
}
ACTS.Oops = {
	seconds = 2,
	still = 0.6,
	pose = function(t, p, a)
		local u = ease(seg(t, 0.05, 0.35)) * (1 - ease(seg(t, 1.4, 1.8)))
		p.y, p.turn = 8 * u, -0.14 * u * calm(a)
	end,
	front = word("OOPS", 1.6),
}

local CHEWS = { 1.1, 1.35, 1.8, 2.05, 2.5, 2.75, 3.2, 3.45 }
ACTS.Popcorn = {
	seconds = 4.4,
	still = 1.55,
	pose = function(t, p)
		p.y = 2.5 * beats(t, CHEWS, 0.2) - 3 * beat(t, 0.1, 0.3)
	end,
	front = function(pen, t, a)
		if t > 0.35 and t < 4.3 then
			onFace(
				pen,
				"Glasses",
				a,
				glasses("3d", a),
				-60 * (1 - out(seg(t, 0.35, 0.55))) - 70 * seg(t, 4, 4.3) ^ 2,
				1
			)
		end
		local side = if a.noseX < -12 then -1 else 1
		local x = side * max(30, min(abs(a.noseX), 44) + 22)
		local y = max(min(a.low, 38) - 6, 24)
		local mouth = a.nose + Vector2.new(0, 3)
		for k = 0, 3 do
			for j = 0, 1 do
				local u = seg(t, 0.75 + k * 0.7 + j * 0.12, 1.12 + k * 0.7 + j * 0.12)
				if u > 0 and u < 1 then
					local from = x + (if j == 1 then 8 else -6)
					pen.put(
						"Kernel" .. j,
						EmoteArt.kernel(),
						from + (mouth.X - from) * u,
						y - 22 + (mouth.Y - y + 22) * u - 26 * sin(u * math.pi),
						{ turn = u * 5 }
					)
				end
			end
		end
		pen.put(
			"Bucket",
			EmoteArt.bucket(step(t, 6) % 2),
			x,
			y + 14,
			{ scale = shown(t, 0, 4), ay = 0.8, turn = 0.05 * sin(t * 4) }
		)
	end,
}

ACTS.SlowClap = {
	seconds = 4.3,
	still = 1.45,
	pose = function(t, p, a)
		p.turn = 0.05 * sin(t * 3.7) * calm(a)
		p.y = -10 * seg(t, 0.02, 0.3) * (1 - seg(t, 3.9, 4.2)) + 2 * beats(t, CLAPS, 0.3)
	end,
	front = function(pen, t, a)
		local open = 1
		for _, at in CLAPS do
			open =
				min(open, if t < at then 1 - seg(t, at - 0.16, at) ^ 2 else out(seg(t, at + 0.12, at + 0.5)))
		end
		local s, y, d = shown(t, 0.05, 3.9), max(30, min(a.low, 44) + 4), 15 + open * 22
		pen.put("Left", EmoteArt.glove(true), -d, y, { scale = s, turn = 0.22 + 0.2 * open, ay = 0.62 })
		pen.put("Right", EmoteArt.glove(), d, y, { scale = s, turn = -0.22 - 0.2 * open, ay = 0.62 })
		for _, at in CLAPS do
			lines(pen, 0, y - 20, (t - at) / 0.28, 8, 16, 34)
		end
	end,
}

ACTS.TinyViolin = {
	seconds = 4.8,
	still = 2,
	pose = function(t, p, a)
		local u = seg(t, 0.3, 0.6) * (1 - seg(t, 4, 4.3))
		p.turn = 0.13 * sin(t * 3.9) * u * calm(a)
		p.x = 3 * sin(t * 3.9) * u
		p.y = 5 * seg(t, 3.7, 3.9) * (1 - seg(t, 4.2, 4.5))
	end,
	back = function(pen, t, a)
		-- The spotlight: only where it stands on the pet, wider for a bigger one.
		local s = seg(t, 0.1, 0.25) * (1 - seg(t, 4.3, 4.45))
		if s <= 0 then
			return
		end
		local from, to = min(-104, a.up - 40), a.low + 6
		local grow = max(0.36, (a.half + 14) / (to - from))
		for k = 0, 1 do
			local color = if k == 1 then EmoteArt.tint("#fff6cd") else EmoteArt.tint("#fff0b4")
			local y = from
			while y < to do
				local w = round((14 + (y - from) * grow - k * 8) / 2) * 2
				pen.box(-w, y, w * 2, min(4, to - y), color, 1 - (if k == 1 then 0.17 else 0.15) * s)
				y += 4
			end
		end
	end,
	front = function(pen, t, a)
		local s, q = shown(t, 0.2, 4.2), sin(t * 3.9)
		local x = clamp(a.nose.X, -12, 14)
		local y = max(a.nose.Y + 13, a.pose.y + min(a.low, 40) - 14)
		pen.put("Violin", EmoteArt.violin(), x, y, { scale = s, turn = -1.05 + 0.06 * q, ay = 0.6 })
		pen.put(
			"Bow",
			EmoteArt.bow(),
			x + 3 + cos(1) * q * 9,
			y + 2 - sin(1) * q * 9,
			{ scale = s, turn = -1 }
		)
		for k = 0, 5 do
			local u = (t - 0.55 - k * 0.52) / 1.5
			if u > 0 and u < 1 then
				pen.put(
					"Note" .. k,
					EmoteArt.note(k % 2),
					min(44, a.half * 0.7 + 16) + (k % 3 - 1) * 9 + u * 14 + sin(u * 8 + k) * 4,
					y - 12 - u * 52,
					{ scale = min(1, u * 8, (1 - u) * 8), turn = 0.2 * sin(u * 9) }
				)
			end
		end
		local r = seg(t, 3.35, 3.85)
		if r > 0 and t < 4.55 then
			pen.put(
				"Rose",
				EmoteArt.rose(),
				46 - 30 * r,
				min(a.low, 44) - 6 - 46 * sin(r * math.pi),
				{ turn = -1.9 + r * 3.4, scale = 1 - seg(t, 4.4, 4.55) }
			)
		end
	end,
}

local SPIN = { 3, 8, 5, 9, 2, 7, 4, 6 }
ACTS.ScoreCard = {
	seconds = 3.9,
	still = 2.6,
	pose = function(t, p, a, e)
		p.y = -4 * beat(t, 0.02, 0.3) + (if t > 1.95 then 3 * beat(t, 1.95, 0.25) else 0)
		p.turn = if t > 2.1 and t < 3.5
			then 0.09 * sin((t - 2.1) * 9) * (if e.score > 9 then 1 else 0.8) * calm(a)
			else 0
	end,
	front = function(pen, t, a, e)
		local rolling = t < 1.95
		local n = if rolling then SPIN[floor(26 * out(seg(t, 0.3, 1.95))) % 8 + 1] else e.score
		local x, y, hit = min(46, a.half + 15), min(a.low, 44) * 0.4, beat(t, 1.95, 0.3)
		pen.put(
			"Card",
			EmoteArt.card(n, not rolling and e.score == 10),
			x,
			y + 16,
			{ scale = shown(t, 0.02, 3.5) * (1 + 0.22 * hit), turn = 0.09 + 0.05 * sin(t * 5), ay = 0.85 }
		)
		if e.score == 10 then
			burst(pen, x, y - 30, (t - 1.97) / 0.7, { "#ffe28a", "#ffffff", "#ffc93f" }, 12, 52)
		else
			lines(pen, x + 2, y - 30, (t - 1.97) / 0.25, 8, 30, 44)
		end
	end,
}

ACTS.Tomato = {
	seconds = 4.2,
	still = 0.55,
	hits = true,
	pose = function(t, p, a, e)
		local wind, throw = pop(seg(t, 0.25, 0.5)) * (1 - seg(t, 0.58, 0.66)), beat(t, 0.6, 0.4)
		p.turn = (0.32 * throw - 0.28 * wind) * e.side * calm(a)
		p.x = (9 * throw - 7 * wind) * e.side
		p.y = if t > 1.3 and t < 2.6 then -5 * abs(sin((t - 1.3) * 9)) else 0
	end,
	front = function(pen, t, a, e)
		local x, y = min(a.half, 60) * 0.5 * e.side, -min(a.low, 44) * 0.2 - 20
		local u = seg(t, 0.64, 1.06)
		if t < 0.64 then
			local w = seg(t, 0.25, 0.5)
			pen.put(
				"Tomato",
				EmoteArt.tomato(),
				x - w * 26 * e.side,
				y - w * 10,
				{ scale = shown(t, 0.02, 9), turn = -w * 0.8 * e.side }
			)
		elseif u < 1 then
			local to = e.target()
			local sx, sy = x - 26 * e.side, y - 10
			pen.put(
				"Tomato",
				EmoteArt.tomato(),
				sx + (to.X - sx) * u,
				sy + (to.Y - sy) * u - 44 * sin(u * math.pi),
				{ turn = u * 9 * e.side }
			)
		end
	end,
	reactPose = function(t, p, b, e)
		local h = beat(t, 1.06, 0.35)
		p.x = 14 * e.side * h
		p.turn = (0.42 * e.side * h + (if t > 1.5 and t < 2.7 then 0.05 * sin(t * 14) else 0)) * calm(b)
	end,
	react = function(pen, t, b)
		if t >= 1.06 and t < 3.7 then
			local slide = seg(t, 2.6, 3.7) ^ 2
			pen.put(
				"Splat",
				EmoteArt.splat(b.gap, round(4 * seg(t, 1.3, 2.4)), t < 2.6),
				b.mid.X,
				b.mid.Y + slide * 70,
				{
					turn = b.tilt,
					scale = (0.6 + 0.4 * pop(seg(t, 1.06, 1.2))) * (1 - seg(t, 3.35, 3.7)),
					ay = 0.4,
				}
			)
		end
		local k = (t - 1.06) / 0.5
		if k > 0 and k < 1 then
			for i = 0, 10 do
				local a, d = i / 11 * 6.283, out(k) * (26 + 16 * EmoteArt.chance(i, 2))
				pen.dot(
					b.mid.X + cos(a) * d,
					b.mid.Y + sin(a) * d * 0.8 + 22 * k * k,
					if i % 3 == 0 then "#ffe6a0" else "#e63a3a",
					if k < 0.5 then 2 else 1
				)
			end
		end
	end,
}

-- The bath is as wide as the pet needs; `n` cells between its walls.
local function bath(a: Pet): number
	return max(30, round(a.tub.half) - 3)
end
-- The bath stands on what the pet stands on or hangs over, and the pet comes along: nothing of it shows under the bath.
local TUB_TALL = 42 -- from its rim to its feet
local function settle(t: number, a: Pet, e: Scene): number
	local gap = if e.ground then e.ground - (a.tub.rim + TUB_TALL) else 0
	return gap * ease(seg(t, 0, 0.26)) * (1 - ease(seg(t, 5.3, 5.6)))
end
ACTS.CrybabyBath = {
	seconds = 5.6,
	still = 2.9,
	tucks = function(t)
		return t > 0.16 and t < 5.2
	end,
	pose = function(t, p, a, e)
		local lounge, cry = seg(t, 2.2, 3.2), seg(t, 0.6, 0.8) * (1 - seg(t, 3.3, 3.5))
		p.y = settle(t, a, e)
			- 4 * beat(t, 0.1, 0.3)
			+ cry * 1.5 * sin(t * 38)
			+ lounge * (1 - seg(t, 5, 5.3)) * 2.5 * sin(t * 3.4)
		p.turn = (cry * 0.05 * sin(t * 19) + lounge * 0.05 * sin(t * 2.6) * (1 - seg(t, 5, 5.3))) * calm(a)
		if a.tub.cut and t > 0.16 and t < 5.2 then
			-- Halfway down the bath's straight wall, so that nothing hangs out underneath.
			p.cut = a.tub.rim + 13 + settle(t, a, e)
		end
	end,
	back = function(pen, t, a, e)
		pen.put(
			"TubBack",
			EmoteArt.tubBack(bath(a)),
			a.tub.x,
			a.tub.rim + 6 + settle(t, a, e),
			{ scale = shown(t, 0.03, 5.15), ay = 5 / 12 }
		)
	end,
	front = function(pen, t, a, e)
		local s, n = shown(t, 0.03, 5.15), bath(a)
		local rim, x = a.tub.rim + settle(t, a, e), a.tub.x
		local level = if t < 2.1 then 0 else min(3, 1 + floor((t - 2.1) / 0.4))
		if t > 0.7 and t < 3.6 then
			local flow = min(1, (t - 0.7) * 3) * (1 - seg(t, 3.2, 3.6))
			for under = 1, 0, -1 do
				for i, eye in a.eyes do
					local side = if #a.eyes > 1 then (if i == 1 then -1 else 1) else -a.facing
					-- Into the bath, whichever side of it the eye is on.
					local wall = x + side * (n - 6)
					local throw = clamp((wall - eye.X) * side, 8, 30)
					if #a.eyes == 1 and (wall - eye.X) * side < 8 then
						throw = -8
					end
					for k = 0, 12 do
						local u = (k + t * 13) % 13 / 13
						local px = eye.X + side * (4 + u * throw * flow)
						local py = eye.Y - 14 * sin(min(1, u * 1.5) * math.pi) * flow + u * (rim - eye.Y)
						if py < rim then
							pen.dot(
								px,
								py,
								if under == 1 then "#2f8fd0" elseif k % 3 == 0 then "#ffffff" else "#8fdcff",
								if under == 1 then 3 else 2
							)
						end
					end
				end
			end
		end
		local rise = seg(t, 3.2, 3.5)
		if rise > 0 and t < 5.2 then
			pen.put(
				"Duck",
				EmoteArt.duck(a.facing < 0),
				x - a.facing * (n - 14),
				rim
					+ 2
					+ 26 * (1 - pop(rise))
					+ 2 * sin(t * 3.4 + 1)
					+ (if t > 5.05 then 40 * (t - 5.05) else 0),
				{ turn = 0.1 * sin(t * 3.4), ay = 0.8 }
			)
		end
		pen.put("TubFront", EmoteArt.tubFront(n, step(t, 7) % 4, level), x, rim, { scale = s, ay = 5 / 28 })
	end,
}

ACTS.BigBrain = {
	seconds = 5,
	still = 2.8,
	pose = function(t, p, a)
		local grown, gone = seg(t, 1.5, 2), seg(t, 3.45, 3.5)
		p.y = 3 * grown * (1 - gone) + 3 * beats(t, PUMPS, 0.25)
		p.turn = (1 - gone) * grown * 0.16 * sin(t * 4.2) * calm(a)
		p.lift = 26 * seg(t, 0.9, 1.6) * (1 - seg(t, 3.5, 3.9))
	end,
	front = function(pen, t, a)
		local n = if t < 0.3 then 0 elseif t < 0.9 then 7 elseif t < 1.5 then 10 else 14
		local off = seg(t, 3.5, 4.6)
		if n > 0 and off <= 0 then
			pen.put(
				"Brain" .. n,
				EmoteArt.brain(n),
				a.top.X,
				a.top.Y + 5,
				{ scale = 1 + 0.3 * beats(t, PUMPS, 0.25), turn = a.lean, ay = 0.93 }
			)
		elseif off > 0 and off < 1 then
			local function fly(o: number): (number, number)
				local q = o * 9
				return a.top.X + sin(q) * 34 * (0.5 + o), a.top.Y - 20 - o * 70 + cos(q * 1.3) * 18
			end
			for k = 1, 4 do
				local o = off - k * 0.035
				if o > 0 then
					local x, y = fly(o)
					pen.dot(x, y, "#ffffff", if k < 3 then 2 else 1)
				end
			end
			local x, y = fly(off)
			pen.put("Brain14", EmoteArt.brain(14), x, y, { scale = 1 - off * 0.85, turn = off * 12.6 })
		end
		if t > 0.3 and t < 3.5 then
			onFace(pen, "Glasses", a, glasses("nerd", a), 0, shown(t, 0.3, 3.3))
		end
		if t > 1.6 and t < 3.6 then
			for k = 0, 3 do
				local u = seg(t, 1.6 + k * 0.16, 1.9 + k * 0.16) * (1 - seg(t, 3.3, 3.45))
				local angle = ({ -3.05, -0.1, -2.55, -0.6 })[k + 1] + sin(t * 1.3) * 0.1
				pen.put(
					"Sign" .. k,
					EmoteArt.sign(k),
					a.top.X + cos(angle) * 50,
					a.top.Y - 14 + sin(angle) * 46,
					{ scale = pop(u), turn = 0.2 * sin(t * 3 + k) }
				)
			end
		end
		if t > 2.1 and t < 3.5 then
			local x, y = a.top.X + sin(a.lean) * 41, a.top.Y - cos(a.lean) * 41
			pen.put("Bulb", EmoteArt.bulb(t > 2.35), x, y, { scale = shown(t, 2.1, 3.35), ay = 0.95 })
			lines(pen, x, y - 20, (t - 2.35) / 0.35, 8, 16, 28)
		end
	end,
}

ACTS.TheStare = {
	seconds = 5,
	still = 2,
	hits = true,
	pose = function(t, p, a, e)
		local there = ease(seg(t, 0.35, 1.7)) * (1 - ease(seg(t, 3.8, 4.7)))
		-- The Phoenix stops earlier, or its wings hide whoever it stares at.
		local near = min(44, a.half) + max(0, a.zoom - 1.5) * 28
		local far = max(0, e.apart - near - min(40, e.reach) + 6)
		-- Over to the other one, onto what that one stands on.
		p.x, p.y = e.side * far * there, e.rise * there
		p.turn = e.side * 0.1 * there * calm(a)
		p.scale = 1 + 0.12 * there
	end,
	front = function(pen, t, a, e)
		local s = shown(t, 0.15, 4.5)
		local look = if (t > 2.3 and t < 2.42) or (t > 2.75 and t < 2.87)
			then "blink"
			elseif t < 0.45 then "middle"
			elseif e.side > 0 then "right"
			else "left"
		local apart = max(13, a.gap) * a.pose.scale
		for d = if a.gap > 0 then -1 else 0, if a.gap > 0 then 1 else 0, 2 do
			pen.put(
				"Eye" .. d,
				EmoteArt.googly(look),
				a.mid.X + d * apart * cos(a.tilt),
				a.mid.Y + d * apart * sin(a.tilt) - 2,
				{ scale = s * (if a.gap > 0 then 0.92 else 1.1) * a.pose.scale, turn = a.tilt }
			)
		end
	end,
	reactPose = function(t, p, b, e)
		local lean = seg(t, 1.3, 1.8) * (1 - seg(t, 4, 4.4))
		p.x = e.side * 10 * lean + (if t > 2 and t < 3.9 then sin(t * 50) else 0)
		p.turn = e.side * 0.2 * lean * calm(b)
	end,
	react = function(pen, t, b, e)
		if t > 1.7 and t < 4 then
			for k = 0, 1 do
				local u = ((t - 1.7) / 0.9 + k * 0.5) % 1
				pen.put(
					"Sweat" .. k,
					EmoteArt.drop(),
					b.top.X + e.side * (b.wide * 0.35 + k * 7 + u * 8),
					b.top.Y - 8 + u * 30,
					{ scale = min(1, u * 6, (1 - u) * 5) }
				)
			end
		end
	end,
}

ACTS.Clowned = {
	seconds = 5,
	still = 1.95,
	hits = true,
	pose = function(t, p, a, e)
		local q = beats(t, HONKS, 0.2)
		p.turn = -0.06 * e.side * q * calm(a)
		p.y = 3 * q + (if t > 3 and t < 4.2 then -5 * abs(sin((t - 3) * 10)) else 0)
	end,
	front = function(pen, t, a, e)
		local squeezed = false
		for _, at in HONKS do
			squeezed = squeezed or (t > at and t < at + 0.14)
		end
		local x = e.side * min(44, a.half + 12)
		pen.put(
			"Horn",
			EmoteArt.horn(squeezed, e.side < 0),
			x,
			4,
			{ scale = shown(t, 0.03, 4.4) * (if squeezed then 1.12 else 1), turn = -0.2 * e.side }
		)
		for _, at in HONKS do
			local u = (t - at) / 0.3
			if u > 0 and u < 1 then
				for j = -1, 1 do
					for d = 0, 2 do
						pen.dot(
							x + e.side * (32 + out(u) * 14 + d * 3),
							-4 + j * (9 + u * 8 + d * 2),
							"#ffffff",
							1
						)
					end
				end
			end
		end
	end,
	reactPose = function(t, p, b)
		p.y = 5 * beat(t, 1.05, 0.22) + 2 * (beat(t, 1.9, 0.2) + beat(t, 2.5, 0.2) + beat(t, 2.7, 0.2))
		p.turn = if t > 3 then 0.08 * sin((t - 3) * 7) * (1 - seg(t, 4, 4.4)) * calm(b) else 0
	end,
	react = function(pen, t, b)
		local u, off = seg(t, 0.75, 1.05), seg(t, 4.4, 4.7) ^ 2
		if u <= 0 or off >= 1 then
			return
		end
		-- A small head needs more room between the curls, or its eyes are gone.
		local n = round(b.wide / 2 + clamp(11 - b.wide * 0.14, 6, 9))
		-- The curls hug the sides of the head: a wide head sinks deeper into them.
		local sink = max(0, ((n / 2 - 0.5) * 0.78 - 4) * 2)
		pen.put(
			"Wig",
			EmoteArt.wig(n),
			b.top.X,
			b.top.Y + sink - 90 * (1 - u * u) - 70 * off,
			{ turn = b.lean + off * 2, ay = EmoteArt.wigFoot(n), scale = 1 - off * 0.6 }
		)
		local grow = if t < 1.35
			then 0
			else 1 + 0.55 * (beat(t, 1.9, 0.25) + beat(t, 2.5, 0.2) + beat(t, 2.7, 0.2))
		pen.put("Nose", EmoteArt.nose(), b.nose.X, b.nose.Y, {
			scale = grow * pop(seg(t, 1.35, 1.55)) * (1 - off) * clamp(b.wide / 34, 0.75, 1.15),
		})
	end,
}

return ACTS
