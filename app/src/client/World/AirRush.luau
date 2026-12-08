--!strict
-- Downward-rushing air during an ascent, scaled by the answer's tier:
--   1 Grounded / Treetop / Kite: gentle breeze lines and soft air puffs.
--   2 Cloud Nine: crisp diagonal streaks and light slipstream trails.
--   3 Jet Stream: dense white/cyan torrents, curved slipstream arcs beside the balloons, wind ribbons.
--   4 Sky High: everything above plus thicker torrents and outer-edge speed lines.
--   5 True Noillirk: gold/cyan/magenta torrents, golden-prismatic aurora, shooting stars, gold edge aura.
-- No rings or circles around the mascot: all motion is vertical/diagonal streaks. Every sprite is pooled
-- once; a tier only switches on its share of the pool (strict caps), and the whole layer is driven by
-- the World's single RenderStepped loop, so it adds no connections.

local Art = require(script.Parent.Art)

export type Update = (dt: number, time: number, level: number, intensity: number, centerY: number, quiet: boolean?) -> ()

local AirRush = {}

local STREAKS = 160
local STREAK_CAP = { 60, 100, 130, 160, 160 }
local EDGE_LINES = 24
local ARCS = 4
local PUFFS = 10
local RIBBONS = 6
local SHOOTING_STARS = 6
-- Answers settled below QUIET_BELOW metres keep the Village crisp: no air puffs, ribbons, arcs or
-- edge lines, and only a sparse, faint set of streaks.
local QUIET_STREAKS = 10
AirRush.QUIET_BELOW = 750

local WHITE = Color3.fromHex("#FFFFFF")
local CYAN = Color3.fromHex("#9FEFFF")
local GOLD = Color3.fromHex("#FFD86B")
local MAGENTA = Color3.fromHex("#FF7AD9")
local PRISM = { GOLD, CYAN, MAGENTA }

type Streak = {
	frame: Frame,
	x: number,
	y: number,
	speed: number,
	length: number,
	trans: number?,
	thick: number?,
}

local function round(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function fade(frame: Frame, from: number, to: number, rotation: number?)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation or 90
	gradient.Transparency = NumberSequence.new(from, to)
	gradient.Parent = frame
	return gradient
end

function AirRush.create(parent: Frame): Update
	local rng = Random.new(4410)
	local streaks: { Streak } = {}
	for i = 1, STREAKS do
		-- Soft streaks melt into the sky; crisp ones read as fast near layers. Every fifth drifts over the
		-- centre, kept lighter so the mascot and answer pill stay clear.
		local crisp = rng:NextNumber() < 0.4
		local middle = i % 5 == 0
		local x = if middle then rng:NextNumber(0.32, 0.68) elseif i % 2 == 0 then rng:NextNumber(0.02, 0.32) else rng:NextNumber(0.68, 0.98)
		local trans = if crisp and not middle then rng:NextNumber(0.15, 0.4) else rng:NextNumber(0.55, 0.85)
		local frame = Art.box(parent, 0, 0, 2, 30, if i % 3 == 0 then CYAN else WHITE)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		round(frame)
		streaks[i] = {
			frame = frame,
			x = x,
			y = rng:NextNumber(),
			speed = rng:NextNumber(0.55, 1.7),
			length = rng:NextNumber(0.5, 1.9),
			trans = trans,
			thick = if crisp then rng:NextNumber(2, 3.5) else rng:NextNumber(1.5, 2.5),
		}
	end
	local edgeLines: { Streak } = {}
	for i = 1, EDGE_LINES do
		local left = i % 2 == 0
		local frame = Art.box(parent, 0, 0, 3, 80, WHITE)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		round(frame)
		fade(frame, 1, 0)
		edgeLines[i] = {
			frame = frame,
			x = if left then rng:NextNumber(0.01, 0.1) else rng:NextNumber(0.9, 0.99),
			y = rng:NextNumber(),
			speed = rng:NextNumber(1.6, 2.2),
			length = rng:NextNumber(0.8, 1.4),
		}
	end
	local puffs: { Streak } = {}
	for i = 1, PUFFS do
		local frame = Art.box(parent, 0, 0, 26, 12, WHITE)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		round(frame)
		puffs[i] = {
			frame = frame,
			x = rng:NextNumber(0.1, 0.9),
			y = rng:NextNumber(),
			speed = rng:NextNumber(0.25, 0.4),
			length = 1,
		}
	end
	-- Curved slipstream arcs: tall ellipse strokes masked to their outer half, so each reads as a
	-- "(" or ")" peeling down beside the balloons, never a circle around the mascot.
	local arcs = {}
	for i = 1, ARCS do
		local side = if i % 2 == 0 then 1 else -1
		local frame = Art.box(parent, 0, 0, 1, 1, WHITE)
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		round(frame)
		local stroke = Instance.new("UIStroke")
		stroke.Color = if i <= 2 then WHITE else CYAN
		stroke.Thickness = 2.5
		stroke.Parent = frame
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = if side < 0 then 0 else 180
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.2),
			NumberSequenceKeypoint.new(0.45, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = stroke
		arcs[i] = { frame = frame, stroke = stroke, side = side, phase = math.floor((i - 1) / 2) * 0.5 }
	end
	-- Trailing wind ribbons that stream down either side of the balloons.
	local ribbons = {}
	for i = 1, RIBBONS do
		local frame = Art.box(parent, 0, 0, 5, 120, if i % 2 == 0 then CYAN else WHITE)
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Visible = false
		round(frame)
		fade(frame, 0.2, 1)
		ribbons[i] = { frame = frame, side = if i % 2 == 0 then 1 else -1, lane = math.ceil(i / 2) }
	end
	-- True Noillirk only: aurora shimmer, gold edge aura and diagonal shooting stars.
	local aurora = Art.box(parent, 0, 0, 1, 1, WHITE)
	aurora.Size = UDim2.fromScale(1.6, 1)
	aurora.AnchorPoint = Vector2.new(0.5, 0)
	aurora.Visible = false
	local auroraGradient = Instance.new("UIGradient")
	auroraGradient.Rotation = 20
	auroraGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, GOLD),
		ColorSequenceKeypoint.new(0.35, MAGENTA),
		ColorSequenceKeypoint.new(0.65, CYAN),
		ColorSequenceKeypoint.new(1, GOLD),
	})
	auroraGradient.Parent = aurora
	local edges = {}
	for i = 1, 2 do
		local edge = Art.box(parent, 0, 0, 1, 1, GOLD)
		edge.Size = UDim2.new(0, 70, 1, 0)
		edge.AnchorPoint = Vector2.new(if i == 1 then 0 else 1, 0)
		edge.Position = UDim2.fromScale(if i == 1 then 0 else 1, 0)
		edge.Visible = false
		fade(edge, 0, 1, if i == 1 then 0 else 180)
		edges[i] = edge
	end
	local stars: { Streak } = {}
	for i = 1, SHOOTING_STARS do
		local frame = Art.box(parent, 0, 0, 90, 3, PRISM[i % 3 + 1])
		frame.AnchorPoint = Vector2.new(1, 0.5)
		frame.Rotation = 35
		frame.Visible = false
		round(frame)
		fade(frame, 1, 0, 0)
		stars[i] = {
			frame = frame,
			x = rng:NextNumber(-0.4, 0.7),
			y = (i - 1) / SHOOTING_STARS,
			speed = rng:NextNumber(0.9, 1.4),
			length = rng:NextNumber(0.7, 1.2),
		}
	end

	local shown = {
		streaks = 0,
		edges = false,
		puffs = false,
		arcs = false,
		ribbons = false,
		stars = false,
		aura = false,
	}
	local palette = 0

	local function toggle(list: { any }, on: boolean, key: string)
		if (shown :: any)[key] ~= on then
			(shown :: any)[key] = on
			for _, item in list do
				local frame = if typeof(item) == "Instance" then item else item.frame
				frame.Visible = on
			end
		end
	end

	return function(dt: number, time: number, level: number, intensity: number, centerY: number, quiet: boolean?)
		local size = parent.AbsoluteSize
		local w, h = size.X, size.Y
		local active = intensity > 0.01 and level > 0 and h > 0
		local full = active and not quiet
		local prism = full and level >= 5
		-- Recolour the streak pool only when switching between white/cyan and prismatic.
		local wanted = if prism then 2 else 1
		if wanted ~= palette then
			palette = wanted
			for i, s in streaks do
				s.frame.BackgroundColor3 = if prism
					then PRISM[i % 3 + 1]
					elseif i % 3 == 0 then CYAN
					else WHITE
			end
			for _, e in edgeLines do
				e.frame.BackgroundColor3 = if prism then GOLD else WHITE
			end
		end
		-- Streaks: only the tier's cap is switched on; the rest stay hidden and are never touched.
		local cap = if active then STREAK_CAP[math.clamp(level, 1, 5)] else 0
		if quiet then
			cap = math.min(cap, QUIET_STREAKS)
		end
		if cap ~= shown.streaks then
			for i, s in streaks do
				s.frame.Visible = i <= cap
			end
			shown.streaks = cap
		end
		if cap > 0 then
			local fast = level >= 3
			local base = if level >= 5
				then 3.0
				elseif level == 4 then 2.6
				elseif level == 3 then 2.0
				elseif level == 2 then 1.2
				else 0.55
			local tilt = if level == 2 then 18 elseif level == 1 then 8 else 4
			local long = if level >= 4 then 110 elseif level == 3 then 80 elseif level == 2 then 60 else 44
			for i = 1, cap do
				local s = streaks[i]
				s.y = (s.y + dt * base * s.speed) % 1.2
				local drift = if level == 2 then -0.12 * s.y else 0
				s.frame.Position = UDim2.fromScale(s.x + drift, s.y - 0.1)
				s.frame.Size = UDim2.fromOffset(s.thick or 2, long * s.length)
				s.frame.Rotation = tilt
				s.frame.BackgroundTransparency = 1 - intensity * (1 - (s.trans or 0.5)) * (if quiet then 0.45 else 1)
			end
		end
		local calm = full and level == 1
		toggle(puffs, calm, "puffs")
		if calm then
			for i, p in puffs do
				p.y = (p.y + dt * p.speed) % 1.2
				p.frame.Position = UDim2.fromScale(p.x + math.sin(time + i) * 0.02, p.y - 0.1)
				p.frame.BackgroundTransparency = 1
					- intensity * 0.35 * math.sin(math.clamp(p.y / 1.2, 0, 1) * math.pi)
			end
		end
		local slip = full and level >= 2
		toggle(ribbons, slip, "ribbons")
		if slip then
			for i, r in ribbons do
				local spread = 36 + r.lane * 22
				r.frame.Position =
					UDim2.new(0.5, r.side * spread + math.sin(time * 6 + i) * 6, 0, centerY - 40)
				r.frame.Size = UDim2.fromOffset(
					if level >= 3 then 5 else 3,
					(if level >= 3 then 170 else 90) + math.sin(time * 4 + i) * 20
				)
				r.frame.BackgroundTransparency = 1 - intensity * (if level >= 3 then 0.7 else 0.4)
			end
		end
		local jet = full and level >= 3
		toggle(arcs, jet, "arcs")
		if jet then
			for _, a in arcs do
				local age = (time * (if level >= 4 then 1.6 else 1.15) + a.phase) % 1
				-- Wide of the balloons and tilted outward, so the pair never brackets the mascot as a ring.
				a.frame.Position =
					UDim2.fromOffset(w / 2 + a.side * (125 + age * 45), centerY - 110 + age * 230)
				a.frame.Size = UDim2.fromOffset(34, 120)
				a.frame.Rotation = a.side * 18
				a.stroke.Transparency = 1 - intensity * math.sin(age * math.pi) * 0.85
			end
		end
		local sky = full and level >= 4
		toggle(edgeLines, sky, "edges")
		if sky then
			for _, e in edgeLines do
				e.y = (e.y + dt * e.speed * 1.8) % 1.3
				e.frame.Position = UDim2.fromScale(e.x, e.y - 0.15)
				e.frame.Size = UDim2.fromOffset(3, 120 * e.length)
				e.frame.BackgroundTransparency = 1 - intensity * 0.85
			end
		end
		toggle(stars, prism, "stars")
		toggle({ aurora, edges[1], edges[2] }, prism, "aura")
		if prism then
			auroraGradient.Offset = Vector2.new(math.sin(time * 0.9) * 0.3, 0)
			aurora.Position = UDim2.fromScale(0.5, 0)
			aurora.BackgroundTransparency = 1 - intensity * (0.16 + math.sin(time * 3) * 0.04)
			for i, edge in edges do
				edge.BackgroundTransparency = 1 - intensity * (0.4 + math.sin(time * 4 + i) * 0.1)
			end
			for _, s in stars do
				s.y += dt * s.speed * 0.55
				if s.y > 1.2 then
					s.y, s.x = -0.2, rng:NextNumber(-0.4, 0.7)
				end
				-- Diagonal fall (down-right at the frame's 35° heading), tail fading behind the head.
				s.frame.Position = UDim2.fromScale(s.x + s.y * 0.7, s.y)
				s.frame.Size = UDim2.fromOffset(90 * s.length, 3)
				s.frame.BackgroundTransparency = 1 - intensity * 0.95
			end
		end
	end
end

return AirRush
