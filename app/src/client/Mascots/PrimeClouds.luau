--!strict
-- The clouds Noillirk Prime dives into and bursts out of: round puffs on a pixel grid, painted as one or two colour
-- strips a row. Each cloud has a back half behind the dragon and a front half that hides it. Pictures are painted
-- ahead of time, one a frame, and the frames themselves are pooled.
local PrimeFlight = require(script.Parent.PrimeFlight)
local Screen = require(script.Parent.Parent.Screen)

local CELL = 3
local COLUMNS, ROWS = 128, 96
local HALF = COLUMNS / 2
local FIRST_ROW, LAST_ROW = 3, 88
local CLOUDS = 3 -- the most that share the sky, counting one that is still fading
local PUFFS, DUST = 9, 17
local GROW_STEPS, GONE_STEPS, SQUASH_STEP = 10, 9, 0.025
local ROWS_A_FRAME = 30

type Puff = { number } -- x, y, radius
local SHAPES: { { back: { Puff }, front: { Puff } } } = {
	{ -- wide
		back = {
			{ -33, 3, 12 },
			{ -22, -11, 13 },
			{ -4, -19, 14 },
			{ 16, -15, 14 },
			{ 31, -4, 13 },
			{ -12, 13, 13 },
			{ 14, 14, 13 },
		},
		front = {
			{ 0, 3, 20 },
			{ -26, 6, 13 },
			{ 27, 6, 13 },
			{ -15, -7, 16 },
			{ 13, -8, 17 },
			{ -1, -13, 15 },
			{ -13, 12, 13 },
			{ 13, 13, 13 },
		},
	},
	{ -- tall
		back = {
			{ -26, 8, 12 },
			{ -17, -10, 14 },
			{ -6, -24, 13 },
			{ 11, -25, 12 },
			{ 20, -10, 14 },
			{ 27, 8, 12 },
			{ 0, 17, 13 },
		},
		front = {
			{ 0, 2, 21 },
			{ -19, 9, 14 },
			{ 20, 9, 14 },
			{ -10, -9, 16 },
			{ 11, -11, 16 },
			{ 1, -20, 13 },
			{ -9, 15, 13 },
			{ 10, 15, 13 },
		},
	},
	{ -- long
		back = {
			{ -41, 5, 9 },
			{ -31, -3, 12 },
			{ -14, -13, 13 },
			{ 6, -12, 12 },
			{ 25, -8, 13 },
			{ 39, 4, 10 },
			{ -20, 11, 12 },
			{ 20, 12, 12 },
		},
		front = {
			{ 0, 1, 20 },
			{ -34, 6, 10 },
			{ 34, 6, 10 },
			{ -23, 0, 14 },
			{ 22, 0, 15 },
			{ -9, -6, 16 },
			{ 11, -5, 16 },
			{ -12, 11, 13 },
			{ 12, 11, 13 },
		},
	},
	{ -- two humps
		back = {
			{ -31, 1, 13 },
			{ -21, -15, 14 },
			{ 0, -12, 13 },
			{ 20, -19, 14 },
			{ 32, -2, 13 },
			{ -10, 14, 13 },
			{ 15, 14, 13 },
		},
		front = {
			{ 0, 3, 20 },
			{ -25, 5, 14 },
			{ 26, 5, 14 },
			{ -18, -9, 16 },
			{ 18, -12, 16 },
			{ -1, -6, 17 },
			{ -12, 13, 13 },
			{ 13, 13, 13 },
		},
	},
	{ -- leaning
		back = {
			{ -32, 7, 11 },
			{ -19, -5, 14 },
			{ 2, -17, 14 },
			{ 20, -21, 13 },
			{ 33, -8, 13 },
			{ 32, 8, 11 },
			{ -6, 14, 13 },
			{ 17, 15, 12 },
		},
		front = {
			{ 0, 3, 20 },
			{ -25, 9, 12 },
			{ 27, 5, 14 },
			{ -12, -4, 16 },
			{ 7, -10, 17 },
			{ 19, -13, 15 },
			{ -13, 13, 12 },
			{ 12, 13, 14 },
		},
	},
}
-- Glyphs: 0 clear, 1-4 light to dark, 5 the outline.
local EDGE = Color3.fromHex("#39436B")
local FRONT = {
	Color3.fromHex("#FFFFFF"),
	Color3.fromHex("#EEF1FB"),
	Color3.fromHex("#D3D9EE"),
	Color3.fromHex("#A9B2D6"),
	EDGE,
}
local BACK = {
	Color3.fromHex("#C9D0EA"),
	Color3.fromHex("#B4BCDD"),
	Color3.fromHex("#97A1CB"),
	Color3.fromHex("#7D87B5"),
	EDGE,
}
local DUST_COLORS = {
	Color3.fromHex("#67E8F9"),
	Color3.fromHex("#F0ABFC"),
	Color3.fromHex("#FACC15"),
	Color3.fromHex("#8A6BE0"),
	Color3.fromHex("#F1F5F9"),
}

type Paint = { key: string, color: ColorSequence, opacity: NumberSequence }
-- Per row: the front's left and right half, then the back. A missing strip is clear.
type Picture = { [number]: Paint }
type Strip = { frame: Frame, gradient: UIGradient, shown: string? }
type Sprite = {
	back: Frame,
	front: Frame,
	backScale: UIScale,
	frontScale: UIScale,
	strips: { Strip },
	puffs: { { frame: Frame, scale: UIScale } },
	puffing: boolean,
	cloud: PrimeFlight.Cloud?,
	picture: Picture?,
}
export type Controller = {
	prepare: (PrimeFlight.Plan) -> (),
	update: (PrimeFlight.Plan, number, number, Vector2?) -> (),
	hide: () -> (),
	destroy: () -> (),
	count: () -> number,
}

local PrimeClouds = { SHAPES = SHAPES, PUFFS = PUFFS }

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function pop(u: number): number
	if u <= 0 then
		return 0
	elseif u >= 1 then
		return 1
	end
	u -= 1
	return 1 + u * u * (2.9 * u + 1.9)
end

local depths = buffer.create(COLUMNS * ROWS * 4)
local frontTones, backTones = buffer.create(COLUMNS * ROWS), buffer.create(COLUMNS * ROWS)

-- Shades every puff as a ball, nearest wins, then outlines the union.
local function raster(
	tones: buffer,
	puffs: { Puff },
	cloud: PrimeFlight.Cloud,
	grow: number,
	gone: number,
	squash: number,
	delay: number
)
	buffer.fill(tones, 0, 0)
	for i = 0, COLUMNS * ROWS - 1 do
		buffer.writef32(depths, i * 4, -1)
	end
	local spread = 1 - 0.6 * gone
	for i, puff in puffs do
		local r = puff[3]
			* cloud.size
			* pop((grow - delay - (i - 1) * 0.05) / 0.5)
			* (1 - smooth(gone * 1.5 - (i - 1) * 0.06))
		if r >= 1 then
			local side = if cloud.flip then -1 else 1
			local cx = HALF + side * puff[1] * cloud.size * spread * (1 + squash)
			local cy = ROWS / 2 + puff[2] * cloud.size * spread * (1 - squash)
			for y = math.max(1, math.floor(cy - r)), math.min(ROWS - 2, math.floor(cy + r)) do
				local dy = (y + 0.5 - cy) / r
				local room = 1 - dy * dy
				if room > 0 then
					local half = math.sqrt(room) * r
					local first = math.max(1, math.ceil(cx - half - 0.5))
					for x = first, math.min(COLUMNS - 2, math.floor(cx + half - 0.5)) do
						local dx = (x + 0.5 - cx) / r
						local h = math.sqrt(math.max(0, room - dx * dx))
						local depth = h * r + (i - 1) * 0.8
						local k = y * COLUMNS + x
						if depth > buffer.readf32(depths, k * 4) then
							buffer.writef32(depths, k * 4, depth)
							local light = -0.38 * dx - 0.72 * dy + 0.5 * h
							buffer.writeu8(
								tones,
								k,
								if light > 0.62
									then 1
									elseif light > 0.28 then 2
									elseif light > -0.12 then 3
									else 4
							)
						end
					end
				end
			end
		end
	end
	for y = 1, ROWS - 2 do
		for k = y * COLUMNS + 1, y * COLUMNS + COLUMNS - 2 do
			if buffer.readu8(tones, k) == 0 then
				local a, b = buffer.readu8(tones, k - 1), buffer.readu8(tones, k + 1)
				local c, d = buffer.readu8(tones, k - COLUMNS), buffer.readu8(tones, k + COLUMNS)
				if (a > 0 and a < 5) or (b > 0 and b < 5) or (c > 0 and c < 5) or (d > 0 and d < 5) then
					buffer.writeu8(tones, k, 5)
				end
			end
		end
	end
end

-- Runs of one glyph become a gradient's hard steps. It holds twenty keys, so ten runs; a busier strip merges its
-- shortest shades into a neighbour.
local function strip(glyphs: { number }, colors: { [number]: Color3 }): Paint?
	local starts: { number }, kinds: { number } = {}, {}
	for i, glyph in glyphs do
		if i == 1 or glyph ~= glyphs[i - 1] then
			table.insert(starts, i)
			table.insert(kinds, glyph)
		end
	end
	if #kinds == 1 and kinds[1] == 0 then
		return nil
	end
	while #kinds > 10 do
		local spare, into, shortest = 0, 0, math.huge
		for run = 1, #kinds do
			local kind = kinds[run]
			if kind > 0 and kind < 5 then
				local before, after = kinds[run - 1] or 0, kinds[run + 1] or 0
				local other = if before > 0 and before < 5
					then run - 1
					elseif after > 0 and after < 5 then run + 1
					else 0
				local length = (starts[run + 1] or #glyphs + 1) - starts[run]
				if other > 0 and length < shortest then
					spare, into, shortest = run, other, length
				end
			end
		end
		if spare == 0 then
			-- Only outlines and gaps are left: give the shortest one inside the row to its neighbour.
			for run = 2, #kinds - 1 do
				local length = starts[run + 1] - starts[run]
				if length < shortest then
					spare, into, shortest = run, if kinds[run - 1] > 0 then run - 1 else run + 1, length
				end
			end
		end
		kinds[spare] = kinds[into]
		for run = #kinds, 2, -1 do
			if kinds[run] == kinds[run - 1] then
				table.remove(kinds, run)
				table.remove(starts, run)
			end
		end
	end
	local shades: { ColorSequenceKeypoint }, clear: { NumberSequenceKeypoint } = {}, {}
	local function key(time: number, glyph: number)
		table.insert(shades, ColorSequenceKeypoint.new(time, colors[if glyph == 0 then 4 else glyph]))
		table.insert(clear, NumberSequenceKeypoint.new(time, if glyph == 0 then 1 else 0))
	end
	key(0, kinds[1])
	for run = 2, #kinds do
		local time = (starts[run] - 1) / #glyphs
		key(time - 0.001, kinds[run - 1])
		key(time, kinds[run])
	end
	key(1, kinds[#kinds])
	return {
		key = table.concat(starts, ",") .. ":" .. table.concat(kinds, ","),
		color = ColorSequence.new(shades),
		opacity = NumberSequence.new(clear),
	}
end

local function paint(cloud: PrimeFlight.Cloud, grow: number, gone: number, squash: number): Picture
	local shape = SHAPES[cloud.shape]
	raster(frontTones, shape.front, cloud, grow, gone, squash, 0.12)
	raster(backTones, shape.back, cloud, grow, gone, squash, 0)
	local picture: Picture = {}
	local left, right, behind = table.create(HALF, 0), table.create(HALF, 0), table.create(COLUMNS, 0)
	for y = FIRST_ROW, LAST_ROW do
		local shown = 0
		for x = 0, COLUMNS - 1 do
			local k = y * COLUMNS + x
			local front = buffer.readu8(frontTones, k)
			if x < HALF then
				left[x + 1] = front
			else
				right[x - HALF + 1] = front
			end
			-- Nobody sees the back through the front, so there it just carries on.
			if front == 0 then
				shown = buffer.readu8(backTones, k)
			end
			behind[x + 1] = shown
		end
		local at = (y - FIRST_ROW) * 3
		picture[at + 1] = strip(left, FRONT) :: any
		picture[at + 2] = strip(right, FRONT) :: any
		picture[at + 3] = strip(behind, BACK) :: any
	end
	return picture
end
PrimeClouds.paint = paint

-- The whole step a moment of a cloud's life is drawn with.
local function moment(grow: number, gone: number, squash: number): string
	if gone > 0 then
		return "gone" .. math.min(GONE_STEPS, math.ceil(gone * GONE_STEPS))
	elseif grow < 1 then
		return "grow" .. math.clamp(math.ceil(grow * GROW_STEPS), 1, GROW_STEPS)
	end
	return "full" .. math.clamp(math.round(squash / SQUASH_STEP), -3, 3)
end

local function picture(cloud: PrimeFlight.Cloud, name: string): Picture
	local step = tonumber(name:sub(5)) or 0
	if name:sub(1, 4) == "grow" then
		return paint(cloud, step / GROW_STEPS, 0, 0)
	elseif name:sub(1, 4) == "gone" then
		return paint(cloud, 1, step / GONE_STEPS, 0)
	end
	return paint(cloud, 1, 0, step * SQUASH_STEP)
end

local function look(cloud: PrimeFlight.Cloud): string
	return `{cloud.shape}:{cloud.flip}:{cloud.size}`
end

local function noise(value: number): number
	return (math.sin(value * 127.1 + 3.7) * 43758.5453) % 1
end

function PrimeClouds.create(parent: Instance): Controller
	local sprites: { Sprite } = {}
	local cache: { [string]: { [string]: Picture } } = {} -- by how the cloud looks, so a moved plan keeps them
	local jobs: { { cloud: PrimeFlight.Cloud, name: string } } = {}
	local nextJob = 1
	local shown = 0

	local dustLayer = Screen.frame(parent, { Name = "PrimeDust", ZIndex = 0 })
	local dust: { { frame: Frame, age: number, from: Vector2, slid: number, id: number } } = {}
	for i = 1, DUST do
		local frame = Screen.frame(dustLayer, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = DUST_COLORS[(i - 1) % #DUST_COLORS + 1],
			BackgroundTransparency = 0,
			Visible = false,
		})
		dust[i] = { frame = frame, age = math.huge, from = Vector2.zero, slid = 0, id = i }
	end
	local dustClock, dustNext = 0, 1

	local function half(name: string, z: number): (Frame, UIScale)
		local frame = Screen.frame(parent, { Name = name, ZIndex = z, Visible = false })
		local scale = Instance.new("UIScale")
		scale.Parent = frame
		return frame, scale
	end
	local function newSprite(): Sprite
		local back, backScale = half("PrimeCloudBack", -1)
		local front, frontScale = half("PrimeCloudFront", 2)
		local puffs = {}
		for i = 1, PUFFS do
			local frame = Screen.frame(parent, { Name = "PrimeCloudPuff", ZIndex = 3, Visible = false })
			local scale = Instance.new("UIScale")
			scale.Parent = frame
			-- A little round ball: two crossed bars for the rim, a body and a lit corner.
			local n = 2 + i % 3
			local function bar(w: number, h: number, x: number, y: number, color: Color3)
				Screen.frame(frame, {
					Position = UDim2.fromOffset((x - w / 2) * CELL, (y - h / 2) * CELL),
					Size = UDim2.fromOffset(w * CELL, h * CELL),
					BackgroundColor3 = color,
					BackgroundTransparency = 0,
				})
			end
			bar(2 * n + 1, 2 * n - 1, 0, 0, FRONT[4])
			bar(2 * n - 1, 2 * n + 1, 0, 0, FRONT[4])
			bar(2 * n - 1, 2 * n - 1, 0, 0, FRONT[3])
			bar(n, n, -(n - 1) / 2, -(n - 1) / 2, FRONT[1])
			puffs[i] = { frame = frame, scale = scale }
		end
		return {
			back = back,
			front = front,
			backScale = backScale,
			frontScale = frontScale,
			strips = {},
			puffs = puffs,
			puffing = false,
			cloud = nil,
			picture = nil,
		}
	end

	local function addRows(sprite: Sprite, rows: number)
		for _ = 1, rows do
			local row = #sprite.strips // 3
			if row > LAST_ROW - FIRST_ROW then
				return
			end
			for part = 1, 3 do
				local behind = part == 3
				local frame = Screen.frame(if behind then sprite.back else sprite.front, {
					Position = UDim2.fromOffset(
						(if part == 2 then 0 else -HALF) * CELL,
						(row + FIRST_ROW - ROWS / 2) * CELL
					),
					Size = UDim2.fromOffset((if behind then COLUMNS else HALF) * CELL, CELL),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 0,
					Visible = false,
				})
				local gradient = Instance.new("UIGradient")
				gradient.Parent = frame
				table.insert(sprite.strips, { frame = frame, gradient = gradient, shown = nil })
			end
		end
	end
	local function ready(sprite: Sprite): boolean
		return #sprite.strips >= (LAST_ROW - FIRST_ROW + 1) * 3
	end

	local function apply(sprite: Sprite, next: Picture)
		if sprite.picture == next then
			return
		end
		sprite.picture = next
		for i, each in sprite.strips do
			local ink = next[i]
			local name = if ink then ink.key else nil
			if each.shown ~= name then
				each.shown = name
				if ink then
					each.gradient.Color, each.gradient.Transparency = ink.color, ink.opacity
				end
				each.frame.Visible = ink ~= nil
			end
		end
	end

	local function release(sprite: Sprite)
		sprite.cloud = nil
		sprite.back.Visible, sprite.front.Visible = false, false
		sprite.puffing = false
		for _, puff in sprite.puffs do
			puff.frame.Visible = false
		end
	end

	local function find(cloud: PrimeFlight.Cloud, name: string): Picture
		local id = look(cloud)
		local mine = cache[id]
		if not mine then
			mine = {}
			cache[id] = mine
		end
		local found = mine[name]
		if not found then
			found = picture(cloud, name)
			mine[name] = found
		end
		return found
	end

	local function sprinkle(plan: PrimeFlight.Plan, t: number, dt: number, fluke: Vector2?)
		dustClock += dt * 26
		local slid = plan.slide(t)
		while dustClock >= 1 do
			dustClock -= 1
			if fluke and t > 0.15 and t < plan.seconds - 0.5 then
				local speck = dust[dustNext]
				dustNext = dustNext % DUST + 1
				speck.age, speck.from, speck.slid = 0, fluke, slid
			end
		end
		for i, speck in dust do
			speck.age += dt
			local u = speck.age / 0.62
			speck.frame.Visible = u < 1
			if u < 1 then
				local size = math.max(1.5, (4 + i % 3) * (1 - 0.7 * u) * plan.scale * 0.8)
				speck.frame.Size = UDim2.fromOffset(size, size)
				speck.frame.Position = UDim2.new(
					0.5,
					speck.from.X + math.sin(i * 2.4) * 13 * u,
					0,
					speck.from.Y + slid - speck.slid + (6 + i % 5 * 3) * u
				)
				speck.frame.BackgroundTransparency = u
			end
		end
	end

	-- Puffs knocked loose where the dragon breaks the cloud.
	local function burst(sprite: Sprite, cloud: PrimeFlight.Cloud, plan: PrimeFlight.Plan, t: number)
		local u = (t - cloud.hit) / 0.45
		local on = u >= 0 and u < 1
		if not on then
			if sprite.puffing then
				sprite.puffing = false
				for _, puff in sprite.puffs do
					puff.frame.Visible = false
				end
			end
			return
		end
		sprite.puffing = true
		local away = (if cloud.side > 0 then -1 else 1) * cloud.direction
		local eased = (1 - (1 - u) ^ 2.2) * 0.6 * plan.cell / 4.2
		local at = cloud.edge + Vector2.new(0, plan.slide(t))
		for i, puff in sprite.puffs do
			local seed = cloud.hit * 31 + i
			local angle = (noise(seed) - 0.5) * 2.5 + (if away > 0 then 0 else math.pi)
			local offset = Vector2.new(
				math.cos(angle) * (150 + 190 * noise(seed + 50)),
				math.sin(angle) * (120 + 140 * noise(seed + 70)) - 30
			) * eased
			local size = (1.6 + 2.6 * noise(seed + 20)) * (1 - u)
			puff.frame.Visible = size > 0.35
			puff.scale.Scale = plan.cell / CELL * size / (2.5 + i % 3)
			puff.frame.Position = UDim2.new(0.5, at.X + offset.X, 0, at.Y + offset.Y)
		end
	end

	local controller: Controller
	controller = {
		-- A new climb: line up every picture its clouds will need, soonest first.
		prepare = function(plan: PrimeFlight.Plan)
			controller.hide()
			local kept = {}
			for _, cloud in plan.clouds do
				kept[look(cloud)] = true
			end
			for id in cache do
				if not kept[id] then
					cache[id] = nil
				end
			end
			table.clear(jobs)
			nextJob = 1
			for _, cloud in plan.clouds do
				for step = 1, GROW_STEPS do
					table.insert(jobs, { cloud = cloud, name = "grow" .. step })
				end
				table.insert(jobs, { cloud = cloud, name = "full0" })
				for step = 1, 3 do
					table.insert(jobs, { cloud = cloud, name = "full" .. step })
					table.insert(jobs, { cloud = cloud, name = "full" .. -step })
				end
				for step = 1, GONE_STEPS do
					table.insert(jobs, { cloud = cloud, name = "gone" .. step })
				end
			end
		end,
		update = function(plan: PrimeFlight.Plan, t: number, dt: number, fluke: Vector2?)
			-- One small piece of work a frame: first the pooled strips, then the pictures.
			local busy = false
			if #plan.clouds > 0 then
				for i = 1, CLOUDS do
					if not sprites[i] then
						sprites[i] = newSprite()
					end
					if not ready(sprites[i]) then
						addRows(sprites[i], ROWS_A_FRAME)
						busy = true
						break
					end
				end
			end
			while not busy and jobs[nextJob] do
				local job = jobs[nextJob]
				nextJob += 1
				local mine = cache[look(job.cloud)]
				if t < job.cloud.die + 0.5 and not (mine and mine[job.name]) then
					find(job.cloud, job.name)
					busy = true
				end
			end
			shown = 0
			for _, sprite in sprites do
				local cloud = sprite.cloud
				if cloud and not PrimeFlight.cloud(plan, cloud, t) then
					release(sprite)
				end
			end
			for _, cloud in plan.clouds do
				local state = PrimeFlight.cloud(plan, cloud, t)
				if state then
					local mine: Sprite? = nil
					for _, sprite in sprites do
						if sprite.cloud == cloud then
							mine = sprite
							break
						elseif not sprite.cloud and not mine then
							mine = sprite
						end
					end
					if mine then
						if not ready(mine) then
							addRows(mine, ROWS)
						end
						mine.cloud = cloud
						apply(mine, find(cloud, moment(state.grow, state.gone, state.squash)))
						local at = state.at + state.shift * plan.cell
						local position = UDim2.new(0.5, math.round(at.X), 0, math.round(at.Y))
						mine.back.Position, mine.front.Position = position, position
						mine.backScale.Scale, mine.frontScale.Scale = plan.cell / CELL, plan.cell / CELL
						mine.back.Visible, mine.front.Visible = true, true
						burst(mine, cloud, plan, t)
						shown += 1
					end
				end
			end
			sprinkle(plan, t, dt, fluke)
		end,
		hide = function()
			for _, sprite in sprites do
				release(sprite)
			end
			for _, speck in dust do
				speck.age = math.huge
				speck.frame.Visible = false
			end
			shown, dustClock = 0, 0
		end,
		destroy = function()
			for _, sprite in sprites do
				sprite.back:Destroy()
				sprite.front:Destroy()
				for _, puff in sprite.puffs do
					puff.frame:Destroy()
				end
			end
			dustLayer:Destroy()
			table.clear(sprites)
			table.clear(cache)
			table.clear(jobs)
		end,
		count = function()
			return shown
		end,
	}
	return controller
end

return PrimeClouds
