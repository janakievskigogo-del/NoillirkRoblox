--!strict
-- Procedural pixel sculpting for the TRUE NOILLIRK rigs. Everything rasterizes into the row strings that
-- Pixel.rig parts draw, so each scanline packs its shading into one gradient frame.
local Plumage = {}

export type Grid = { width: number, height: number, cells: { { string } } }
-- One shading ramp: lit edge, body, shadowed edge.
export type Ramp = { hi: string, main: string, lo: string }
export type WingOptions = {
	-- Shoulder in grid cells; the wing sweeps up and back toward screen left.
	x: number,
	y: number,
	reach: number,
	feathers: number,
	-- Zone ramps from root to tip; `root` alternates with `rootAlt` per feather.
	root: Ramp,
	rootAlt: Ramp,
	mid: Ramp,
	tip: Ramp,
	stars: { string },
	starDensity: number,
	seed: number,
	-- Optional feather range so a wing can split into hinged arm and primary layers.
	first: number?,
	last: number?,
	coverts: boolean?,
	-- Arm direction from the shoulder; defaults to up and back.
	arm: Vector2?,
	-- Fan angles in degrees for the innermost and outermost flight feathers (0 = down, 90 = back).
	spread: { number }?,
}

function Plumage.grid(width: number, height: number): Grid
	local cells = {}
	for y = 1, height do
		local row = table.create(width, ".")
		cells[y] = row
	end
	return { width = width, height = height, cells = cells }
end

function Plumage.set(grid: Grid, x: number, y: number, glyph: string)
	if x >= 1 and y >= 1 and x <= grid.width and y <= grid.height then
		grid.cells[y][x] = glyph
	end
end

function Plumage.get(grid: Grid, x: number, y: number): string
	if x >= 1 and y >= 1 and x <= grid.width and y <= grid.height then
		return grid.cells[y][x]
	end
	return "."
end

-- Stable 0..1 noise so stars and scale flecks never shimmer between builds.
function Plumage.hash(x: number, y: number, seed: number): number
	local n = math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453
	return n - math.floor(n)
end

-- Stamp a hand-drawn row block (dots stay transparent) at a grid offset.
function Plumage.stamp(grid: Grid, x: number, y: number, rows: { string })
	for dy, pattern in rows do
		for dx = 1, #pattern do
			local glyph = pattern:sub(dx, dx)
			if glyph ~= "." then
				Plumage.set(grid, x + dx - 1, y + dy - 1, glyph)
			end
		end
	end
end

-- A 1-cell dark silhouette around every filled cell, including diagonals for crisp pixel corners.
function Plumage.outline(grid: Grid, glyph: string)
	local marks = {}
	for y = 1, grid.height do
		for x = 1, grid.width do
			if grid.cells[y][x] == "." then
				local edge = false
				for dy = -1, 1 do
					for dx = -1, 1 do
						local near = Plumage.get(grid, x + dx, y + dy)
						if near ~= "." and near ~= glyph then
							edge = true
						end
					end
				end
				if edge then
					table.insert(marks, { x, y })
				end
			end
		end
	end
	for _, mark in marks do
		grid.cells[mark[2]][mark[1]] = glyph
	end
end

function Plumage.rows(grid: Grid): { string }
	local rows = {}
	for y = 1, grid.height do
		rows[y] = table.concat(grid.cells[y])
	end
	return rows
end

local function shade(ramp: Ramp, across: number): string
	return if across < -0.35 then ramp.hi elseif across > 0.45 then ramp.lo else ramp.main
end

-- Paint one capsule feather with a rounded tip. `along` 0..1 picks the colour zone, `across` the lit edge.
function Plumage.feather(
	grid: Grid,
	base: Vector2,
	direction: Vector2,
	length: number,
	width: number,
	zone: (number, number, number, number) -> string?
)
	local tip = base + direction * length
	local normal = Vector2.new(-direction.Y, direction.X)
	local left = math.floor(math.min(base.X, tip.X) - width - 1)
	local right = math.ceil(math.max(base.X, tip.X) + width + 1)
	local top = math.floor(math.min(base.Y, tip.Y) - width - 1)
	local bottom = math.ceil(math.max(base.Y, tip.Y) + width + 1)
	for y = top, bottom do
		for x = left, right do
			local p = Vector2.new(x - 0.5, y - 0.5) - base
			local along = p:Dot(direction) / length
			local side = p:Dot(normal)
			if along >= 0 and along <= 1 then
				local half = width * (1 - 0.3 * along)
				local inside = math.abs(side) <= half
				if inside and along > 0.8 then
					local u, v = side / half, (along - 0.8) / 0.2
					inside = u * u + v * v <= 1
				end
				if inside then
					local glyph = zone(along, side / half, x, y)
					if glyph then
						Plumage.set(grid, x, y, glyph)
					end
				end
			end
		end
	end
end

-- Layered seraphim / griffin wing: flight feathers fan from the arm, coverts overlap their roots.
-- Every feather is shaded pixel by pixel (lit leading edge, body, overlap shadow) through three zones.
function Plumage.wing(grid: Grid, options: WingOptions)
	local shoulder = Vector2.new(options.x, options.y)
	local arm = (options.arm or Vector2.new(-0.78, -0.63)).Unit
	local count = options.feathers
	local first, last = options.first or 1, options.last or count
	local function paint(index: number, along: number, across: number, x: number, y: number): string
		local base = if index % 2 == 0 then options.rootAlt else options.root
		local ramp = if along < 0.34 then base elseif along < 0.68 then options.mid else options.tip
		if along > 0.28 and Plumage.hash(x, y, options.seed) < options.starDensity then
			return options.stars[(x + y) % #options.stars + 1]
		end
		-- The quill line keeps neighbouring feathers readable as separate sculpted forms.
		if math.abs(across) < 0.18 and along > 0.12 and along < 0.85 then
			return ramp.hi
		end
		return shade(ramp, across)
	end
	-- Outer primaries first so inner secondaries overlap them toward the body.
	for index = last, first, -1 do
		local f = (index - 1) / math.max(1, count - 1)
		local base = shoulder + arm * options.reach * (0.18 + 0.82 * f)
		-- Inner secondaries trail down-back, outer primaries sweep up-back.
		local spread = options.spread or { 35, 125 }
		local angle = math.rad(spread[1] + (spread[2] - spread[1]) * f)
		local direction = Vector2.new(-math.sin(angle), math.cos(angle))
		local length = options.reach * (0.42 + 0.5 * f ^ 0.8)
		Plumage.feather(grid, base, direction, length, 1.55, function(along, across, x, y)
			return paint(index, along, across, x, y)
		end)
	end
	if options.coverts ~= false then
		local coverts = math.max(3, count - 2)
		for index = coverts, 1, -1 do
			local f = (index - 1) / math.max(1, coverts - 1)
			local base = shoulder + arm * options.reach * (0.05 + 0.72 * f)
			local angle = math.rad(32 + 70 * f)
			local direction = Vector2.new(-math.sin(angle), math.cos(angle))
			Plumage.feather(grid, base, direction, options.reach * 0.3, 1.45, function(along, across, x, y)
				local ramp = if index % 2 == 0 then options.rootAlt else options.root
				if along > 0.55 and Plumage.hash(x, y, options.seed + 9) < options.starDensity * 0.6 then
					return options.stars[(x * 3 + y) % #options.stars + 1]
				end
				return shade(ramp, across)
			end)
		end
	end
end

return Plumage
