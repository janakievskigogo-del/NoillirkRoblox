--!strict
-- Noillirk Prime's cloud climb: it swims wide across the sky, dives into a cloud on one side and bursts out of
-- another on the other side. True Noillirk's climb (PrimeClimb.RUSH) flies two trips in a sky that falls much faster;
-- the shorter time the server gives it speeds up everything else. A plan is a list of legs (curves the head flies) joined by cloud pairs. One seed decides
-- the clouds' side, height, size and shape, so the same seed always flies the same climb. Pure maths: Mascot.luau
-- places the rig with it, NoillirkPrime.luau poses the joints and PrimeClouds.luau draws the clouds.

local PrimeClimb = require(game:GetService("ReplicatedStorage").Shared.PrimeClimb)

-- What the rig draws instead of its own idle while Mascot flies it.
export type Pose = {
	wind: number?, -- 0..1 wind-up in the resting coil before take-off; the fields below are for the flight
	joints: { [number]: Vector2 }?, -- model pixels; a joint inside a cloud is missing
	head: boolean?,
	heading: number?, -- radians, 0 = up
	swim: number?, -- 0..1 from the resting face to the flying one
	beat: number?,
	fold: number?, -- 0..1 wings folded for the dive
}
export type Rig = { joints: { Vector2 }, distance: { number }, pose: Pose? }
-- X is relative to the screen's centre line. `start` and `home` are the rig's pivot at take-off and at rest.
-- `limit` is where the open sky ends on the right when a panel stands there.
export type View = {
	width: number,
	height: number,
	scale: number,
	start: Vector2,
	home: Vector2,
	limit: number?,
}
export type Cloud = {
	shape: number,
	flip: boolean,
	size: number,
	side: number, -- 1 = the dragon goes in here, -1 = it comes out here
	direction: number,
	at: Vector2,
	edge: Vector2,
	born: number,
	hit: number,
	shut: number,
	die: number,
}
type Spot = { side: number, at: Vector2, shape: number, flip: boolean, size: number }
type Curve = (number) -> Vector2
type Leg = {
	from: Spot?,
	into: Spot?,
	points: { Vector2 },
	direction: number,
	starts: number,
	fly: number,
	curve: Curve,
	seconds: number,
	travel: { number },
	places: { Vector2 },
	length: number,
	leaving: number, -- speed at the end, px/s
}
export type Plan = {
	rig: Rig,
	view: View,
	trips: number,
	seconds: number,
	cell: number,
	scale: number,
	legs: { Leg },
	clouds: { Cloud },
	slide: (number) -> number,
}
export type CloudState = {
	at: Vector2,
	grow: number,
	gone: number,
	squash: number,
	shift: Vector2, -- whole cells
}

local PrimeFlight = {
	SHAPES = 5,
	WIND_BACK = Vector2.new(-9, 13), -- how far the head leans back before take-off, model pixels
	-- Every built rig, so Mascot can hand it a pose. The key goes away with the model.
	rigs = setmetatable({}, { __mode = "k" }) :: { [Instance]: Rig },
}

local TAU = 2 * math.pi
local RISE = 130 / 764 -- how fast the sky slides down, screen heights a second
local RUSH_RISE = 1.9 -- times that in the rush, so the dragon swims steeply up
local HIDDEN = 0.92 -- s between going in and coming out
local RUSH_HIDDEN = 0.66
local STRETCH = 1.4 -- the scale the path was drawn at
local FLYING = { [0] = 2.58, [1] = 2.15, [2] = 3.4 }

local function mix(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function random(seed: number): () -> number
	local state = (seed * 7919 + 104729) % 2147483646 + 1
	local function roll(): number
		state = state * 48271 % 2147483647
		return state / 2147483647
	end
	for _ = 1, 4 do
		roll()
	end
	return roll
end

-- A stable number for a prompt id, so everyone in a room gets the same clouds.
function PrimeFlight.seed(text: string): number
	local value = 5381
	for i = 1, #text do
		value = (value * 33 + string.byte(text, i)) % 1000003
	end
	return value
end

-- Clamped cubic through the points; `enter` and `leave` are the velocities at its ends.
local function spline(times: { number }, points: { Vector2 }, enter: Vector2, leave: Vector2): Curve
	local n = #points
	local span: { number } = {}
	for i = 1, n - 1 do
		span[i] = math.max(times[i + 1] - times[i], 1e-4)
	end
	local diagonal: { number }, right: { Vector2 } = {}, {}
	diagonal[1], right[1] = 2 * span[1], 6 * ((points[2] - points[1]) / span[1] - enter)
	for i = 2, n do
		local w = span[i - 1] / diagonal[i - 1]
		if i < n then
			diagonal[i] = 2 * (span[i - 1] + span[i])
			right[i] = 6 * ((points[i + 1] - points[i]) / span[i] - (points[i] - points[i - 1]) / span[i - 1])
		else
			diagonal[i] = 2 * span[i - 1]
			right[i] = 6 * (leave - (points[i] - points[i - 1]) / span[i - 1])
		end
		diagonal[i] -= w * span[i - 1]
		right[i] -= right[i - 1] * w
	end
	local bend: { Vector2 } = {}
	bend[n] = right[n] / diagonal[n]
	for i = n - 1, 1, -1 do
		bend[i] = (right[i] - bend[i + 1] * span[i]) / diagonal[i]
	end
	return function(t: number): Vector2
		local i = 1
		while i < n - 1 and t > times[i + 1] do
			i += 1
		end
		local h = span[i]
		local a, b = (times[i + 1] - t) / h, (t - times[i]) / h
		return points[i] * a
			+ points[i + 1] * b
			+ (bend[i] * (a ^ 3 - a) + bend[i + 1] * (b ^ 3 - b)) * (h * h / 6)
	end
end

-- climb: PrimeClimb's number, 0..2 trips or the rush.
function PrimeFlight.plan(rig: Rig, view: View, climb: number, seed: number): Plan
	local rush = climb == PrimeClimb.RUSH
	local trips = if rush then 2 else climb
	local joints, distance = rig.joints, rig.distance
	local last, body = #joints, distance[#distance]
	local scale, width, height = view.scale, view.width, view.height
	local roll = random(seed * 3 + trips)
	local upright = width < height
	local wide = math.clamp((width - 667) / 765, 0, 1)
	local tall = math.clamp((height - 375) / 389, 0, 1)
	-- The far right and left of the path. On a huge screen it stays within reach of the dragon.
	local middle = view.home.X
	local right = middle + math.min(width * (if upright then 0.279 else mix(0.238, 0.205, wide)), 252 * scale)
	local left = middle - math.min(width * (if upright then 0.279 else mix(0.317, 0.296, wide)), 364 * scale)
	local cell = math.min(scale * mix(2.74, 3, wide), width * (if upright then 0.0059 else 0.0036))
	local limit = view.limit
	if limit and limit + width / 2 > width * 0.5 then
		-- Both clouds fit side by side in what is left, so they get a little smaller.
		cell = math.min(cell, (limit + width / 2) * 0.0037)
		local most = limit - 60 * cell
		if right > most then
			left = math.max(left + most - right, 60 * cell - width / 2)
			right = most
		end
	end
	local reach = (right - left) / 718
	local up = scale / STRETCH
	-- Heights follow the pet's own resting height.
	local rest = view.home.Y - height * (if upright then 0.42 else mix(0.453, 0.432, tall))
	local level = rest + height * (if upright then 0.375 else mix(0.44, 0.4516, tall))
	local high = rest + height * (if upright then 0.333 else mix(0.341, 0.408, tall))
	local low = rest + height * (if upright then 0.592 else mix(0.592, 0.576, tall))
	local rise = RISE * height * (if rush then RUSH_RISE else 1)
	local hidden = if rush then RUSH_HIDDEN else HIDDEN

	-- The path was drawn on a 1432 x 764 screen with its middle at 716.
	local function X(x: number): number
		return right + (x - 1010) * reach
	end
	local function Y(y: number): number
		return level + (y - 300) * up
	end

	-- Narrow screens: clouds side by side would touch, so each next one sits higher than the sliding old one, and the
	-- first is on the right, clear of the dragon.
	local narrow = X(900) - X(390) < 105 * cell
	local spots: { Spot } = {}
	do
		local side = if roll() < 0.62 or narrow or rush then 1 else -1
		local bag: { number } = {}
		local before: number? = nil
		for i = 1, trips * 2 do
			local y = mix(if narrow and i == 1 then mix(high, low, 0.45) else high, low, roll())
			local gap = (low - high) * 0.22
			if rush then
				-- In at the top and out at the bottom, so every stretch between the clouds goes up.
				y = rest + height * mix(0.27, 0.32, roll())
				if i % 2 == 0 then
					y = rest + height * mix(0.62, 0.68, roll())
					if before and narrow then
						-- Below the cloud it went into, which has slid down meanwhile.
						y = math.min(before + hidden * rise + 60 * cell, rest + height * 0.8)
					end
				end
			elseif before and narrow then
				local slid = before + (if i % 2 == 0 then HIDDEN else 1.05) * rise
				y = mix(high, math.clamp(slid - 58.2 * cell, high, low), roll())
			elseif before and math.abs(y - before) < gap then
				y = if before < (high + low) / 2
					then mix(before + gap, low, roll())
					else mix(high, before - gap, roll())
			end
			before = y
			if #bag == 0 then
				for shape = 1, PrimeFlight.SHAPES do
					bag[shape] = shape
				end
			end
			local x = X(if side > 0 then mix(900, 1012, roll()) else mix(290, 390, roll()))
			spots[i] = {
				side = side,
				at = Vector2.new(x, y),
				shape = table.remove(bag, math.floor(roll() * #bag) + 1) :: number,
				flip = roll() < 0.5,
				size = mix(1, if narrow then 1.04 else 1.16, roll()),
			}
			side = -side
		end
	end

	local start = view.start + (joints[1] + PrimeFlight.WIND_BACK) * scale
	local tail = view.home + joints[last] * scale
	local legs: { Leg } = {}
	local function leg(from: Spot?, into: Spot?, direction: number, points: { Vector2 })
		table.insert(legs, {
			from = from,
			into = into,
			points = points,
			direction = direction,
			starts = 0,
			fly = 0,
			curve = function()
				return points[1]
			end,
			seconds = 0,
			travel = {},
			places = {},
			length = 0,
			leaving = 0,
		})
	end
	if trips == 0 then
		local function stray(): number
			return (roll() - 0.5) * 50 * up
		end
		leg(nil, nil, 1, {
			start,
			Vector2.new(X(650), Y(225) + stray()),
			Vector2.new(X(910), Y(222)),
			Vector2.new(X(1050), Y(320) + stray()),
			Vector2.new(X(920), Y(420)),
			Vector2.new(X(680), Y(330) + stray()),
			Vector2.new(X(440), Y(265)),
			Vector2.new(X(350), Y(350) + stray()),
			Vector2.new(X(480), Y(425)),
			tail,
		})
	else
		for i = 0, trips do
			local from: Spot?, into: Spot? = spots[i * 2], spots[i * 2 + 1]
			local p = if from then from.at else start
			if into then
				local q = into.at
				if rush then
					local bow = mix(8, 24, roll()) * up
					leg(from, into, into.side, {
						p,
						Vector2.new(mix(p.X, q.X, 0.36), mix(p.Y, q.Y, 0.3) + bow),
						Vector2.new(mix(p.X, q.X, 0.7), mix(p.Y, q.Y, 0.68) + bow * 0.5),
						q,
					})
				elseif from or into.side > 0 then
					-- A wavy way across: over, then under.
					local over = mix(62, 100, roll()) * up
					local under = mix(18, 52, roll()) * up
					leg(from, into, into.side, {
						p,
						Vector2.new(mix(p.X, q.X, 0.34), mix(p.Y, q.Y, 0.3) - over),
						Vector2.new(mix(p.X, q.X, 0.68), mix(p.Y, q.Y, 0.7) + under),
						q,
					})
				else
					-- To the left first: a turn on the right side gives the dragon its run-up.
					leg(from, into, into.side, {
						p,
						Vector2.new(X(640), Y(222)),
						Vector2.new(X(830), Y(262)),
						Vector2.new(X(850), Y(372)),
						Vector2.new(X(690), Y(398)),
						Vector2.new(X(530), mix(Y(330), q.Y, 0.5)),
						q,
					})
				end
			elseif from then
				if from.side < 0 then
					leg(from, nil, 1, {
						p,
						Vector2.new(mix(p.X, tail.X, 0.5), mix(p.Y, tail.Y, 0.4) - 62 * up),
						Vector2.new(mix(p.X, tail.X, 0.8), mix(p.Y, tail.Y, 0.8) + 6 * up),
						tail,
					})
				else
					leg(from, nil, -1, {
						p,
						Vector2.new(X(800), mix(p.Y, Y(270), 0.6) - 34 * up),
						Vector2.new(X(590), Y(300)),
						Vector2.new(X(425), Y(318)),
						Vector2.new(X(405), Y(408)),
						Vector2.new(X(520), Y(436)),
						tail,
					})
				end
			end
		end
	end

	-- The flying time is shared out by distance, so a climb lasts the same however its clouds fall.
	local far, total = {}, 0
	for i, each in legs do
		local sum = if i == 1 then 95 * reach else 0
		for n = 2, #each.points do
			sum += (each.points[n] - each.points[n - 1]).Magnitude
		end
		far[i], total = sum, total + sum
	end
	local landing = 0
	for i, each in legs do
		each.starts, each.fly = landing, FLYING[trips] * far[i] / total
		landing += each.fly + (if each.into then hidden else 0)
	end
	local seconds = landing + (if trips > 0 then 1 else 0.92)

	-- Pixels the sky has slid down by time t.
	local function slide(t: number): number
		local ramp, brake = 0.35, 0.75
		local u = math.clamp(t, 0, seconds)
		local d = if u < ramp then u * u / (2 * ramp) else u - ramp / 2
		if u > seconds - brake then
			d -= (u - (seconds - brake)) ^ 2 / (2 * brake)
		end
		return d * rise
	end

	for number, each in legs do
		local count = #each.points
		local lengths: { number } = {}
		for i = 2, count do
			lengths[i] = (each.points[i] - each.points[i - 1]).Magnitude
		end
		-- Measure the real curve between the points and hand the time out again until the pace is even.
		for pass = 1, 4 do
			local travelled = { 0 }
			for i = 2, count do
				travelled[i] = travelled[i - 1]
					+ lengths[i]
					+ (if i == 2 and number == 1 then 95 * reach else 0)
			end
			local times: { number }, points: { Vector2 } = {}, {}
			for i, point in each.points do
				times[i] = each.fly * travelled[i] / travelled[count]
				points[i] = point - Vector2.new(0, slide(each.starts + times[i]))
			end
			local leave
			if each.into then
				leave = Vector2.new(each.direction * 644 * reach, -rise - 60 * reach)
			else
				-- The last stretch traces the dragon's own S from tail to neck, so it curls up into its resting pose.
				local home = view.home - Vector2.new(0, slide(seconds))
				local from, coil = times[count], seconds - each.starts - times[count]
				times[count], points[count] = nil, nil
				for i = last, 1, -2 do
					table.insert(times, from + coil * (1 - math.sqrt(1 - (body - distance[i]) / body)))
					table.insert(points, home + joints[i] * scale)
				end
				leave = Vector2.zero
			end
			local enter = if number == 1
				then Vector2.new(120 * reach, -60 * reach)
				else Vector2.new(each.direction * 682 * reach, -rise - 110 * reach)
			local curve = spline(times, points, enter, leave)
			each.curve, each.seconds = curve, times[#times]
			if pass < 4 then
				for i = 2, count do
					local first = each.fly * travelled[i - 1] / travelled[count]
					local final = each.fly * travelled[i] / travelled[count]
					local measured, a = 0, curve(first)
					for n = 1, 12 do
						local b = curve(mix(first, final, n / 12))
						measured += (b - a).Magnitude
						a = b
					end
					lengths[i] = mix(lengths[i], measured, 0.7)
				end
			end
		end
		-- Dense table: time to distance to place.
		local steps = math.ceil(each.seconds * 240)
		local travel, places = table.create(steps + 1), table.create(steps + 1)
		local at, sum = each.curve(0), 0
		travel[1], places[1] = 0, at
		for i = 1, steps do
			local next = each.curve(each.seconds * i / steps)
			sum += (next - at).Magnitude
			at = next
			travel[i + 1], places[i + 1] = sum, at
		end
		each.travel, each.places, each.length = travel, places, sum
		each.leaving = (sum - travel[steps - 1]) / (each.seconds * 2 / steps)
	end

	local clouds: { Cloud } = {}
	local function cloud(spot: Spot, each: Leg, side: number, at: number, edge: number, times: { number })
		table.insert(clouds, {
			shape = spot.shape,
			flip = spot.flip,
			size = spot.size,
			side = side,
			direction = each.direction,
			at = PrimeFlight.along(each, at),
			edge = PrimeFlight.along(each, edge),
			born = times[1],
			hit = times[2],
			shut = times[3],
			die = times[4],
		})
	end
	for i, each in legs do
		local arrives = each.starts + each.seconds
		if each.from then
			cloud(each.from, each, -1, 0, 44 * cell, {
				each.starts - 0.36,
				each.starts + 0.17,
				each.starts,
				each.starts + body * scale / (each.length / each.seconds) * 0.8 + 0.25,
			})
		end
		if each.into then
			cloud(each.into, each, 1, each.length, each.length - 44 * cell, {
				math.max(arrives - 0.85, if i > 1 then each.starts + 0.2 else 0),
				arrives - 0.27,
				arrives + body * scale / math.max(each.leaving, body * scale / 0.42),
				legs[i + 1].starts - 0.02,
			})
		end
	end
	return {
		rig = rig,
		view = view,
		trips = trips,
		seconds = seconds,
		cell = cell,
		scale = scale,
		legs = legs,
		clouds = clouds,
		slide = slide,
	}
end

function PrimeFlight.along(leg: Leg, distance: number): Vector2
	local travel, places = leg.travel, leg.places
	local a, b = 1, #travel
	while b - a > 1 do
		local middle = (a + b) // 2
		if travel[middle] <= distance then
			a = middle
		else
			b = middle
		end
	end
	local span = travel[b] - travel[a]
	return places[a]:Lerp(
		places[b],
		if span > 1e-6 then math.clamp((distance - travel[a]) / span, 0, 1) else 0
	)
end

local function flown(plan: Plan, leg: Leg, t: number): number
	if t <= 0 then
		return 0
	elseif t >= leg.seconds then
		local body = plan.rig.distance[#plan.rig.distance] * plan.scale
		return if leg.into
			then leg.length + (t - leg.seconds) * math.max(leg.leaving, body / 0.42)
			else leg.length
	end
	local q = t / leg.seconds * (#leg.travel - 1)
	local i = math.floor(q)
	return mix(leg.travel[i + 1], leg.travel[math.min(i + 2, #leg.travel)], q - i)
end

-- The dragon `t` seconds after take-off: where its head joint is on screen, and the pose around it. While the head is
-- in a cloud the place is that cloud's centre; with nothing to show, the joints are empty.
function PrimeFlight.at(plan: Plan, t: number): (Vector2, Pose)
	local rest, distance, scale = plan.rig.joints, plan.rig.distance, plan.scale
	local last, body = #rest, distance[#distance]
	local slid = Vector2.new(0, plan.slide(t))
	local current = 1
	for i, leg in plan.legs do
		if t >= leg.starts then
			current = i
		end
	end
	local leg = plan.legs[current]
	local age = t - leg.starts
	local travelled = flown(plan, leg, age)
	local head = travelled <= leg.length
	local at = PrimeFlight.along(leg, math.min(travelled, leg.length))
	local on = smooth(t / 0.3) * (1 - smooth((t - (plan.seconds - 0.75)) / 0.65))
	local joints: { [number]: Vector2 } = {}
	for i = 1, last do
		local share = distance[i] / body
		local a = travelled - distance[i] * scale
		local place: Vector2? = nil
		if a > leg.length then
			place = nil
		elseif a >= 0 then
			local p = PrimeFlight.along(leg, a)
			local ahead = PrimeFlight.along(leg, math.min(leg.length, a + 3))
			local delta = ahead - PrimeFlight.along(leg, math.max(0, a - 3))
			local size = delta.Magnitude
			if size > 1e-4 then
				local edge = if current > 1 then smooth(a / (60 * scale)) else 1
				local wave = on * edge * 13 * scale * share * math.sin(share * TAU * 1.25 - t * TAU * 1.9)
				p += Vector2.new(-delta.Y, delta.X) * (wave / size)
			end
			place = p
		elseif current == 1 then
			-- Still lying in the coil it is leaving.
			local c = -a / scale
			local j = 1
			while j < last - 1 and distance[j + 1] < c do
				j += 1
			end
			local u = math.clamp((c - distance[j]) / (distance[j + 1] - distance[j]), 0, 1)
			place = plan.view.start
				+ (rest[j]:Lerp(rest[j + 1], u) + PrimeFlight.WIND_BACK * (1 - c / body)) * scale
		end
		if place then
			joints[i] = rest[1] + (place - at) / scale
		end
	end
	local heading = 0
	if head and age > 0 and age < leg.seconds then
		local direction = leg.curve(math.min(age + 0.012, leg.seconds)) - leg.curve(math.max(age - 0.012, 0))
		if direction.Magnitude > 1e-4 then
			heading = math.atan2(direction.Y, direction.X) + math.pi / 2
		end
	end
	local swim = if current == 1 then smooth(t / 0.24) else 1
	if not leg.into then
		swim *= 1 - smooth((t - (plan.seconds - 0.42)) / 0.42)
	end
	return at + slid,
		{
			joints = joints,
			head = head,
			heading = heading,
			swim = swim,
			beat = math.cos(t * TAU * 1.75),
			fold = math.max(
				if leg.into then smooth((age - (leg.seconds - 0.34)) / 0.26) else 0,
				if current > 1 then 1 - smooth(age / 0.34) else 0
			),
		}
end

local function ring(age: number, amount: number, speed: number, fade: number): number
	return if age < 0 then 0 else amount * math.exp(-age * fade) * math.sin(age * speed)
end

-- A cloud `t` seconds after take-off, or nil while it is not there.
function PrimeFlight.cloud(plan: Plan, cloud: Cloud, t: number): CloudState?
	if t < cloud.born or t > cloud.die + 0.45 then
		return nil
	end
	local hit, shut = t - cloud.hit, t - cloud.shut
	local x, y = ring(hit, cloud.direction * (if cloud.side > 0 then 5 else 4), 26, 7), 0
	local squash = ring(hit, 0.07, 24, 6)
	if cloud.side > 0 then
		-- Only a small shiver while the dragon is inside.
		if shut > 0 and t < cloud.die then
			x += math.sin(t * 70) * 0.9
			y += math.cos(t * 61) * 0.6
		end
		squash += ring(shut, 0.05, 30, 9)
	elseif hit < 0 and t > cloud.born + 0.14 then
		x += math.sin(t * 78) * 1.1
	end
	return {
		at = cloud.at + Vector2.new(0, plan.slide(t)),
		grow = (t - cloud.born) / 0.42,
		gone = math.clamp((t - cloud.die) / 0.45, 0, 1),
		squash = squash,
		shift = Vector2.new(math.round(x), math.round(y)),
	}
end

return PrimeFlight
