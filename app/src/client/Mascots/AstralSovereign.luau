--!strict
local Pixel = require(script.Parent.Pixel)
local Plumage = require(script.Parent.Plumage)
local Screen = require(script.Parent.Parent.Screen)

local CELL = 3
local PALETTE = {
	o = Color3.fromHex("#100925"),
	n = Color3.fromHex("#000868"),
	u = Color3.fromHex("#3C0784"),
	v = Color3.fromHex("#9A3FB3"),
	m = Color3.fromHex("#DE3CD4"),
	p = Color3.fromHex("#C685C8"),
	j = Color3.fromHex("#ECBDE2"),
	s = Color3.fromHex("#FCE7F6"),
	w = Color3.fromHex("#FFF9FF"),
	c = Color3.fromHex("#ADFCFF"),
	b = Color3.fromHex("#614565"),
	g = Color3.fromHex("#FFD269"),
	h = Color3.fromHex("#B87932"),
} :: { [string]: Color3 }
local shadow = Color3.fromHex("#110F47")
for key, color in table.clone(PALETTE) do
	PALETTE[string.upper(key)] = color:Lerp(shadow, 0.4)
end

-- Share scanlines across broad surfaces; save the short runs for the eyes, feather tips and claws.
-- The swept brow crosses the eye. The cere, hooked bill and cheek feathers have independent tips.
local HEAD = {
	"..sj..............",
	"...ssjsssss.......",
	"..jsswwwwsssj.....",
	"..jsswwwwsssj.....",
	"..psssssswwwssjgg.",
	".pssjjssnuccnbgghh",
	"psjjpsjsppnnjghh.h",
	"..pjsssjjjssjph..h",
	"..pjsssjjjsspp....",
	"..pjsssjjjsspp....",
	".....jp..jp.......",
	".....jp..jp.......",
}
-- One continuous contour from the rounded croup, through the waist, to the keel of the breast.
local TORSO = {
	"..........................jsjssj",
	".......................vjssswsjj",
	".....vvvvmvv.........uvjjsswssjp",
	"..vvvmvvvvvvvvvvvvvvvjjssssssjpp",
	"..vvvmvvvvvvvvvvvvvvvjjssssssjpp",
	"..vvvmvvvvvvvvvvvvvvvjjssssssjpp",
	"vvvvvvvuuuvvvvvuuuvpjsjjpjjsjp.",
	"vvvvvvvuuuvvvvvuuuvpjsjjpjjsjp.",
	"vvvvvvvuuuvvvvvuuuvpjsjjpjjsjp.",
	"uvvvvuuvuuunnnnnuvvvppjsjpjp...",
	".uvvvuvuun.......nuvvppjjpp....",
	".uvvvuvuun.......nuvvppjjpp....",
	"..uvvvuun...........nuup.p.....",
	"...uvuun.......................",
}
-- The shoulder mantle overlaps the secondaries. Long primaries open into staggered fingers aft.
local ARM = {
	"...mvvvvv........",
	".mvvvmmvvvvv.....",
	"mvvuuvvvvvvmvv...",
	".uvvuuvvvvvvvvvmv",
	".uvvuuvvvvvvvvvmv",
	".uvvuuvvvvvvvvvmv",
	".mvvuuuvvvuuuvvuu",
	".mvvuuuvvvuuuvvuu",
	"....vu...vunn....",
	"....vu...vunn....",
}
local PRIMARIES = {
	"jmmvv................",
	".mmvvvvvvvv..........",
	"...vvuuvvvvvvvvvv....",
	".mmvvvvvvuuuuvvvvvvvu",
	".mmvvvvvvuuuuvvvvvvvu",
	"....vvuuuuvvvvuuuvvuu",
	"....vvuuuuvvvvuuuvvuu",
	"....vvuuuuvvvvuuuvvuu",
	".......uuuuun..vvun..",
	".......uuuuun..vvun..",
	".......uuuuun..vvun..",
}
local FOREARM = {
	".jjjj",
	"jssjj",
	"pssjj",
	".jjpp",
	".jjpp",
	".jjpp",
}
local SHANK = {
	"..pb..",
	"..pb..",
	"..pb..",
	"..pb..",
	"..pb..",
	"..pb..",
	".hbbh.",
	".g..g.",
}
local THIGH = {
	".vvvu..",
	"vvvvvuu",
	"vvvvvuu",
	"vvvvvuu",
	"...vuu.",
	"...vuu.",
	"...vuu.",
}
local HOCK = {
	"..vuuu",
	"..vuuu",
	".vv...",
	"vuu...",
	"unn...",
	"vuu...",
	".vv...",
	".vv...",
	".uuuuu",
}
local TAIL = {
	".s.m................",
	".jsmj...............",
	"msmmv...............",
	".jmvu...............",
	"..vu................",
	"..vu................",
	"..vu................",
	"...vu.........vvvuu.",
	"....uvvvvvvvvuu.....",
	"....uvvvvvvvvuu.....",
	"......uuuuuun.......",
}

type Raster = { rows: { string }, lengths: { number }, vertical: boolean }

-- Trace at GUI resolution so the outline is exactly one pixel around the three-pixel colour cells.
-- Pack along the cheaper axis (usually across a wing, down a shank); matching lines share a Frame.
local function rasterize(art: { string }): Raster
	local width = 0
	for _, row in art do
		width = math.max(width, #row)
	end
	local grid = Plumage.grid(width * CELL + 2, #art * CELL + 2)
	for row, pattern in art do
		for col = 1, #pattern do
			local glyph = pattern:sub(col, col)
			if glyph ~= "." then
				for y = 2 + (row - 1) * CELL, 1 + row * CELL do
					for x = 2 + (col - 1) * CELL, 1 + col * CELL do
						Plumage.set(grid, x, y, glyph)
					end
				end
			end
		end
	end
	Plumage.outline(grid, "o")
	local function pack(vertical: boolean): (Raster, number)
		local rows, lengths = {}, {}
		local cost = 0
		for i = 1, if vertical then grid.width else grid.height do
			local line
			if vertical then
				local chars = {}
				for _, row in grid.cells do
					table.insert(chars, row[i])
				end
				line = table.concat(chars)
			else
				line = table.concat(grid.cells[i])
			end
			if rows[#rows] == line then
				lengths[#rows] += 1
			else
				table.insert(rows, line)
				table.insert(lengths, 1)
				local ink = line:match("[^.].*[^.]") or line:match("[^.]") or ""
				ink = ink:gsub("%.*$", "")
				local runs = 0
				for c = 1, #ink do
					if c == 1 or ink:sub(c, c) ~= ink:sub(c - 1, c - 1) then
						runs += 1
					end
				end
				cost += math.ceil(runs / 10)
			end
		end
		return { rows = rows, lengths = lengths, vertical = vertical }, cost
	end
	local across, a = pack(false)
	local down, b = pack(true)
	return if a <= b then across else down
end

local rasters: { [{ string }]: Raster } = {}

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#3C0784", "#000868", "#FCE7F6", "#DE3CD4", nil, {
		outline = PALETTE.o,
		palette = PALETTE,
	}, "scanlines")

	-- Positions are in sprite cells; joints rotate about a zero-size socket.
	local function sprite(
		name: string,
		art: { string },
		x: number,
		y: number,
		dx: number,
		dy: number,
		dark: boolean?
	): Frame
		local raster = rasters[art]
		if not raster then
			raster = rasterize(art)
			rasters[art] = raster
		end
		local rows = raster.rows
		if dark then
			rows = {}
			for i, row in raster.rows do
				rows[i] = row:upper()
			end
		end
		local layer = part(x * CELL, y * CELL, rows, 0)
		layer.Name = name
		layer.Size = UDim2.fromOffset(0, 0)
		local starts, cursor = {}, 0
		for i, length in raster.lengths do
			starts[i], cursor = cursor, cursor + length
		end
		for _, strip in layer:GetChildren() do
			if strip:IsA("Frame") then
				local column = strip.Position.X.Offset / CELL
				local row = strip.Position.Y.Offset / CELL + 1
				local span = strip.Size.X.Offset / CELL
				local length = raster.lengths[row]
				local left, top = column, starts[row]
				if raster.vertical then
					left, top = top, left
					local gradient = strip:FindFirstChildOfClass("UIGradient") :: UIGradient
					gradient.Rotation = 90
					strip.Size = UDim2.fromOffset(length, span)
				else
					strip.Size = UDim2.fromOffset(span, length)
				end
				strip.Position = UDim2.fromOffset(dx * CELL - 1 + left, dy * CELL - 1 + top)
			end
		end
		return layer
	end

	local function wing(name: string, x: number, y: number, dark: boolean)
		local arm = sprite(name, ARM, x, y, -14, -5, dark)
		local outer = sprite(name .. "Outer", PRIMARIES, -11, -3, -18, -4, dark)
		outer.Parent, outer.ZIndex = arm, 0
		return { arm = arm, outer = outer }
	end

	local function leg(name: string, x: number, y: number, lion: boolean, dark: boolean)
		local upper = sprite(name .. "Upper", if lion then THIGH else FOREARM, x, y, -2, -1, dark)
		local lower = if lion
			then sprite(name, HOCK, 2, 4, -4, 0, dark)
			else sprite(name, SHANK, 0, 5, -2, 0, dark)
		lower.Parent, lower.ZIndex = upper, 0
		lower.Position += UDim2.fromOffset(0, 2)
		return { upper = upper, lower = lower }
	end

	local far = wing("FarWing", 6, -2, true)
	local farHind = leg("FarPaw", -13, 6, true, true)
	local farFront = leg("FarTalon", 2, 6, false, true)
	local tail = sprite("Tail", TAIL, -12, -1, -18, -7)
	local nearHind = leg("NearPaw", -7, 7, true, false)
	local nearFront = leg("NearTalon", 11, 7, false, false)
	local torso = sprite("Torso", TORSO, 0, 0, -16, -5)
	local near = wing("NearWing", 10, 0, false)
	local head = sprite("Head", HEAD, 12, -4, -6, -10)
	far.arm.ZIndex, torso.ZIndex, near.arm.ZIndex, head.ZIndex = 0, 2, 3, 4

	local function spark(holder: Frame, name: string, color: Color3, width: number, height: number): Frame
		return Screen.frame(holder, {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			ZIndex = 2,
		})
	end

	local tuft = Vector2.new(-16, -5) * CELL
	local comet = spark(tail, "CometTail", PALETTE.s, 4, 4)
	comet.Position, comet.Rotation = UDim2.fromOffset(tuft.X, tuft.Y), 45
	local dust, halo, stars = {}, {}, {}
	for i, tint in { PALETTE.s, PALETTE.j, PALETTE.m } do
		dust[i] = spark(tail, "Stardust", tint, 4 - i, 4 - i)
		halo[i] = spark(head, "HaloStar", tint, 7, 2)
		spark(halo[i], "Ray", tint, 2, 7).Position = UDim2.fromScale(0.5, 0.5)
	end
	for i, point in { Vector2.new(-12, 1), Vector2.new(-8, 3), Vector2.new(-3, -1) } do
		local star = spark(torso, "Twinkle", PALETTE.s, 3, 3)
		star.Position, star.Rotation = UDim2.fromOffset(point.X * CELL, point.Y * CELL), 45
		stars[i] = star
	end

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, _brake, flight, clock)
			local phase = if flight and lift > 0.01 then flight.phase * 2 * math.pi else t * 2.3
			local stroke = math.sin(phase)
			local glide = lift * (0.5 + 0.5 * math.cos(clock * 1.2)) ^ 6
			local spread = lift * (1 - glide)
			near.arm.Rotation = 5 * stroke + 24 * lift + 15 * stroke * spread - 18 * glide
			far.arm.Rotation = 34 + near.arm.Rotation * 0.72 + 3 * math.sin(phase + 0.4)
			local flex = math.sin(phase - 0.65) * (2 + 9 * spread)
			near.outer.Rotation, far.outer.Rotation = flex, flex * 0.75

			local stride = 7 * stroke * lift
			nearFront.upper.Rotation, farFront.upper.Rotation = 24 * lift + stride, 24 * lift - stride
			nearFront.lower.Rotation, farFront.lower.Rotation = 47 * lift - stride, 47 * lift + stride
			nearHind.upper.Rotation, farHind.upper.Rotation = -25 * lift - stride, -25 * lift + stride
			nearHind.lower.Rotation, farHind.lower.Rotation = 66 * lift + stride, 66 * lift - stride
			local breath = math.sin(clock * 1.75)
			head.Position = UDim2.fromOffset(36, -12 + breath * (1 - lift))
			head.Rotation = 1.8 * breath - 4 * lift
			tail.Rotation = 5 * math.sin(clock * 2.1) - 8 * lift
			model.Position = UDim2.fromOffset(0, 1.5 * breath - lift + 2 * flinch)
			model.Rotation = -2 * lift + 4 * flinch
			for i, mote in dust do
				local age = (clock * 0.8 + (i - 1) / #dust) % 1
				mote.Position =
					UDim2.fromOffset(tuft.X - 4 - age * 20, tuft.Y - 2 + math.sin(i + age * 5) * 3)
				mote.BackgroundTransparency = 0.15 + age * 0.85
				local a = clock * 1.5 + i * 2 * math.pi / 3
				halo[i].Position = UDim2.fromOffset(4 + math.cos(a) * 13, -38 + math.sin(a) * 4)
				stars[i].BackgroundTransparency = 0.15 + 0.8 * (0.5 + 0.5 * math.sin(clock * 2.3 + i))
			end
		end, { model = model, crouch = 4, rise = 4, pitch = -3, stopPitch = 7 })
end
