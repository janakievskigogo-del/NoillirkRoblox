--!strict
-- Noillirk's one continuous 2D ascent world. There are no full-screen wallpapers. A sky gradient
-- plus pixel-art scenery planes (SceneArt, from tools/world_art/gen.js) sit at fixed world heights,
-- each with its own parallax factor:
--   Forest Pond -> Emerald Canopy -> Windmill & Waterfall Valley -> Snow-capped Ridges -> Starry Stratosphere.
-- The camera height in art pixels is c = track pixels / TRACK_PER_ART. A plane's bottom edge sits at
--   y = anchor + (c * f - o) * k
-- where k is the integer art-pixel scale for this viewport and anchor = mascot line + GROUND * k.
-- Small pooled effects (fireflies, ripples, leaves, birds, windmill sails and the waterfall as pixel-frame
-- loops, drifting balloons, aurora sway, twinkles, shooting stars) bring the planes to life. Everything is a
-- pure function of (c, time), so a reset or a glide back down leaves nothing stray behind.

local Screen = require(script.Parent.Parent.Screen)
local SceneArt = require(script.Parent.SceneArt)
local UpperSky = require(script.Parent.UpperSky)

local TRACK_PER_ART: number = SceneArt.TRACK_PER_ART
local GROUND: number = SceneArt.GROUND
local ART_ROWS = 190 -- target viewport height in art pixels (sets the integer scale k)

type Sprite = { atlas: number, x: number, y: number, w: number, h: number }
type Entry = {
	sprite: string,
	f: number,
	o: number,
	ax: number,
	x: number,
	z: number,
	tile: boolean?,
	show: { number }?,
	tint: string?,
	xs: number?,
	y: number?,
	drift: number?,
	special: string?,
	sway: number?,
	bob: number?,
	-- "mb": the far mountains (behind the valley), "v": the valley world, "m": the sunset cloud deck and its
	-- cliffs (in front of the valley).
	world: string?,
	-- A deck plane's first painted art row: the plane rolls in from the screen's bottom edge (SceneArt.deck).
	deck: number?,
}
type Layer = {
	entry: Entry,
	sprite: Sprite,
	copies: { ImageLabel },
	used: number,
	alpha: number,
	tint: Color3?,
	attach: ((ImageLabel) -> ())?,
}
type Effect = { frame: Frame, x: number, y: number, alpha: number, size: number }
type WaterSet = {
	host: ImageLabel,
	sw: number,
	sh: number,
	data: any,
	ripples: { Frame },
	sparkles: { Frame },
	foam: { Frame },
	streaks: { Frame },
}
type FrameLoop = {
	label: ImageLabel,
	parent: ImageLabel,
	strip: Sprite,
	fw: number,
	frames: number,
	fps: number,
	phase: number,
	frame: number,
}

local SPRITES = SceneArt.sprites :: { [string]: Sprite }
local LAYOUT = SceneArt.layout :: { Entry }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Keyframe tracks of { c, hex, hex? } -> lists of { c, Color3, Color3? }.
type Key = { c: number, colors: { Color3 } }
local function keys(source: { { any } }): { Key }
	local list: { Key } = {}
	for _, row in source do
		local colors = {}
		for i = 2, #row do
			table.insert(colors, Color3.fromHex(row[i]))
		end
		table.insert(list, { c = row[1], colors = colors })
	end
	return list
end
local function sample(list: { Key }, c: number, slot: number): Color3
	if c <= list[1].c then
		return list[1].colors[slot]
	end
	for i = 2, #list do
		local b = list[i]
		if c <= b.c then
			local a = list[i - 1]
			return a.colors[slot]:Lerp(b.colors[slot], smooth((c - a.c) / (b.c - a.c)))
		end
	end
	return list[#list].colors[slot]
end
local SKY = keys(SceneArt.sky)
local TINTS: { [string]: { Key } } = {}
for name, track in SceneArt.tints :: { [string]: { { any } } } do
	TINTS[name] = keys(track)
end

local function showAlpha(show: { number }?, c: number): number
	if not show then
		return 1
	end
	local a, b, d, e = show[1], show[2], show[3], show[4]
	if c <= a or c >= e then
		return 0
	elseif c < b then
		return (c - a) / (b - a)
	elseif c > d then
		return (e - c) / (e - d)
	end
	return 1
end

local function quantize(alpha: number): number
	return math.round(math.clamp(alpha, 0, 1) * 48) / 48
end

-- An atlas without an uploaded asset ID is rebuilt once from AtlasPixels (zstd RGBA) into an
-- EditableImage shared by every plane that uses it (needs Experience Settings > Security > Allow
-- Mesh / Image APIs). false = unavailable, which leaves those planes blank instead of erroring.
local embedded: { [number]: any } = {}
local function embeddedAtlas(index: number): any
	local cached = embedded[index]
	if cached ~= nil then
		return cached or nil
	end
	embedded[index] = false
	local ok, result = pcall(function()
		local source = script.Parent:FindFirstChild("AtlasPixels")
		if not source then
			return nil
		end
		local data = (require(source) :: any)[index]
		if not data then
			return nil
		end
		local size = Vector2.new(data.w, data.h)
		local editable = game:GetService("AssetService"):CreateEditableImage({ Size = size })
		-- Probe with one pixel before decoding megabytes: writes fail while the API is not allowed.
		local allowed = pcall(function()
			editable:WritePixelsBuffer(Vector2.zero, Vector2.one, buffer.create(4))
		end)
		if not allowed then
			editable:Destroy()
			return nil
		end
		local encoding = game:GetService("EncodingService")
		local packed = encoding:Base64Decode(buffer.fromstring(data.zstd))
		local pixels = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(pixels) == data.bytes, "AtlasPixels size mismatch")
		editable:WritePixelsBuffer(Vector2.zero, size, pixels)
		return Content.fromObject(editable)
	end)
	if ok and result then
		embedded[index] = result
		return result
	end
	return nil
end

-- Studio can retain a failed local fetch after a version update. Prefer the
-- generator's content-hashed copies when installed, keeping plain names for older setups.
local studioPaths: { [number]: string } = {}
local pending: { [number]: { ImageLabel } } = {}
local function studioImage(label: ImageLabel, index: number)
	local plain = `rbxasset://textures/noillirk/atlas{index}.png`
	label.Image = studioPaths[index] or plain
	local versioned = SceneArt.localAtlases[index]
	if studioPaths[index] or not versioned or versioned == "" then
		return
	end
	if pending[index] then
		table.insert(pending[index], label)
		return
	end
	local labels = { label }
	pending[index] = labels
	task.defer(function()
		local loaded = false
		local ok = pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({ versioned }, function(_, status)
				loaded = status == Enum.AssetFetchStatus.Success
			end)
		end)
		studioPaths[index] = if ok and loaded then versioned else plain
		pending[index] = nil
		if ok and loaded then
			for _, node in labels do
				if node.Parent then
					node.Image = versioned
				end
			end
		end
	end)
end

local function image(parent: Instance, sprite: Sprite, z: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	local id = (SceneArt.atlases :: { string })[sprite.atlas] or ""
	local studio = select(
		2,
		pcall(function()
			return game:GetService("RunService"):IsStudio()
		end)
	) == true
	-- Studio has a complete local set, including atlases whose uploaded IDs may be unavailable.
	if studio then
		studioImage(label, sprite.atlas)
	else
		local content = if id == "" then embeddedAtlas(sprite.atlas) else nil
		if content then
			label.ImageContent = content
		else
			label.Image = id
		end
	end
	label.ImageRectOffset = Vector2.new(sprite.x, sprite.y)
	label.ImageRectSize = Vector2.new(sprite.w, sprite.h)
	label.ResampleMode = Enum.ResamplerMode.Pixelated
	label.ScaleType = Enum.ScaleType.Stretch
	label.AnchorPoint = Vector2.new(0, 1)
	label.ZIndex = z
	label.Visible = false
	label.Parent = parent
	return label
end

local Scenery = {}

function Scenery.create(parent: Frame)
	local root = Screen.frame(parent, {
		Name = "Scenery",
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = 1,
	})
	local sky = Screen.frame(root, {
		Name = "Sky",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 1,
	})
	local skyGradient = Instance.new("UIGradient")
	skyGradient.Rotation = 90
	skyGradient.Parent = sky
	local skyTop: Color3? = nil
	local skyBottom: Color3? = nil
	-- The mountain zone's sunset (indigo zenith -> violet -> rose -> golden horizon) fades in over
	-- the base sky and cools through dusk to twilight indigo as the climb goes on: a multi-stop gradient
	-- on one frame, blended between keyframes in 1/32 steps, so it is rebuilt only a few dozen times
	-- over the whole zone and costs nothing per frame in between.
	local sunsetArt = SceneArt.sunset :: any
	local sunset = Screen.frame(root, {
		Name = "Sunset",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 1,
	})
	local sunsetGradient = Instance.new("UIGradient")
	sunsetGradient.Rotation = 90
	local sunsetKeys: { Key } = {}
	for _, key in sunsetArt.keys do
		local colors = {}
		for i, stop in key[2] do
			colors[i] = Color3.fromHex(stop[2])
		end
		table.insert(sunsetKeys, { c = key[1], colors = colors })
	end
	local sunsetPositions: { number } = {}
	for i, stop in sunsetArt.keys[1][2] do
		sunsetPositions[i] = stop[1]
	end
	local sunsetStep = -1
	local sunsetColors: { Color3 } = {}
	local function paintSunset(c: number)
		-- step = keyframe index (from 0) + the smoothed blend toward the next one, in 1/32 steps.
		local step = 0
		if c >= sunsetKeys[#sunsetKeys].c then
			step = #sunsetKeys - 1
		elseif c > sunsetKeys[1].c then
			for i = 2, #sunsetKeys do
				if c <= sunsetKeys[i].c then
					local a = sunsetKeys[i - 1]
					step = i - 2 + math.round(smooth((c - a.c) / (sunsetKeys[i].c - a.c)) * 32) / 32
					break
				end
			end
		end
		if step == sunsetStep then
			return
		end
		sunsetStep = step
		local index = math.floor(step)
		local a = sunsetKeys[index + 1]
		local b = sunsetKeys[math.min(index + 2, #sunsetKeys)]
		local t = step - index
		local points = {}
		for i, position in sunsetPositions do
			sunsetColors[i] = a.colors[i]:Lerp(b.colors[i], t)
			table.insert(points, ColorSequenceKeypoint.new(position, sunsetColors[i]))
		end
		sunsetGradient.Color = ColorSequence.new(points)
	end
	paintSunset(0)
	sunsetGradient.Parent = sunset
	local sunsetAlpha = -1
	-- Above 8,000 m the upper sky takes over the gradient from exactly the colour the art leaves there.
	local upper = UpperSky.create(root, sample(SKY, UpperSky.START, 1), sample(SKY, UpperSky.START, 2))

	local planes = Screen.frame(root, { Name = "Planes", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	-- The worlds of the climb, back to front: the far mountains (MountainBack: the far range, the cloud floor
	-- and the massif), the valley, then the sunset cloud deck and its cliffs (MountainWorld). Past 750 m the
	-- deck rolls up from the bottom of the screen and the valley sinks beneath it, while the far mountains
	-- come out behind the valley's skyline (SceneArt.deck): no seam, no clipping. Each world is a screen-sized,
	-- screen-aligned frame, so its planes are placed exactly as if they were drawn straight into Planes.
	local function worldFrame(name: string, z: number): Frame
		return Screen.frame(planes, { Name = name, Size = UDim2.fromScale(1, 1), ZIndex = z })
	end
	local mountainBack = worldFrame("MountainBack", 12)
	local valleyWorld = worldFrame("ValleyWorld", 15)
	local mountainWorld = worldFrame("MountainWorld", 30)
	local worldParents: { [string]: Frame } = { mb = mountainBack, v = valleyWorld, m = mountainWorld }
	local DECK = SceneArt.deck :: any
	-- The veil over the far mountains, painted exactly like the sky behind it: the far planes come out from
	-- under it as one group (none ever shows through another), summits first, as it lifts down the screen.
	local veil = Screen.frame(mountainBack, {
		Name = "Veil",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
		ZIndex = 90,
	})
	local veilGradient = Instance.new("UIGradient")
	veilGradient.Rotation = 90
	veilGradient.Parent = veil
	-- The upper sky's white airliners (Planes.luau) cross high over the cloud deck: in front of the cloud sea
	-- (z 3.9 -> ZIndex 39), behind the cliffs (41 / 42) and every HUD element.
	local airliners =
		Screen.frame(mountainWorld, { Name = "Airliners", Size = UDim2.fromScale(1, 1), ZIndex = 40 })
	local fx = Screen.frame(root, { Name = "Effects", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	-- In front of every world: anything flying here (the valley's red biplane) is never hidden behind a cloud.
	local skyFront = Screen.frame(planes, { Name = "SkyFront", Size = UDim2.fromScale(1, 1), ZIndex = 120 })

	local k = 0
	local motionTime = 0
	local currentC = 0

	-- Child effects attached to every copy of a tiled plane (they scroll and tile with it).
	local sailsAndSmoke: { { blade: ImageLabel?, puff: Frame?, phase: number, px: number, py: number } } = {}
	local trains: { { label: ImageLabel, row: number, w: number, h: number, steam: { Frame } } } = {}
	local ripples: { { frame: Frame, x: number, y: number, phase: number } } = {}
	-- Pixel-frame loops pinned to fixed art-pixel spots on a plane (the valley's windmill sails and waterfall):
	-- whole hand-drawn frames swapped in place, so they stay crisp and locked to the ground they sit on.
	local frameLoops: { FrameLoop } = {}
	local meta = SceneArt.meta :: any
	-- Living water on the valley plane (children of its copy, so they stay locked to the ground): ripples
	-- drifting downstream along the river and the pool's outflow, twinkling sunlight sparkles, white foam
	-- bubbling out from the foot of the waterfall and bright streaks sliding down its face.
	local RIPPLES_RIVER, RIPPLES_OUTFLOW, FOAM, STREAKS = 18, 6, 6, 3
	local waterSets: { WaterSet } = {}
	local function waterFrame(copy: ImageLabel, name: string, color: string, z: number): Frame
		return Screen.frame(copy, {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.fromHex(color),
			Visible = false,
			ZIndex = z,
		})
	end
	local function attachWater(copy: ImageLabel, sprite: Sprite, data: any)
		local set: WaterSet = {
			host = copy,
			sw = sprite.w,
			sh = sprite.h,
			data = data,
			ripples = {},
			sparkles = {},
			foam = {},
			streaks = {},
		}
		for i = 1, RIPPLES_RIVER + RIPPLES_OUTFLOW do
			set.ripples[i] =
				waterFrame(copy, "RiverRipple", if i % 3 == 0 then "#F2FFFC" else "#C8FBF2", copy.ZIndex + 1)
		end
		for i = 1, #data.sparkles do
			set.sparkles[i] =
				waterFrame(copy, "RiverSparkle", if i % 3 == 0 then "#FFFFFF" else "#FFF0B8", copy.ZIndex + 2)
		end
		for i = 1, FOAM do
			set.foam[i] = waterFrame(copy, "FallFoam", "#FFFFFF", copy.ZIndex + 2)
		end
		for i = 1, STREAKS do
			set.streaks[i] = waterFrame(copy, "FallStreak", "#F4FFFF", copy.ZIndex + 2)
		end
		table.insert(waterSets, set)
	end

	local layers: { Layer } = {}
	for _, source in LAYOUT do
		local entry = source
		local show = UpperSky.SHOW[entry.sprite]
		if show then
			entry = table.clone(entry)
			entry.show = show
		end
		local sprite = SPRITES[entry.sprite]
		local layer: Layer = { entry = entry, sprite = sprite, copies = {}, used = 0, alpha = -1, tint = nil }
		local hubs = meta.hubs and meta.hubs[entry.sprite]
		local smoke = meta.smoke and meta.smoke[entry.sprite]
		local rail = meta.rail and meta.rail[entry.sprite]
		local loops = meta.loops and meta.loops[entry.sprite]
		if hubs or smoke then
			-- Windmill sails spin on their hubs; chimney smoke rises from each chimney top.
			layer.attach = function(copy)
				for i, hub in hubs or {} do
					local blade = image(copy, SPRITES.blades, 1)
					blade.Name = "WindmillSails"
					blade.AnchorPoint = Vector2.new(0.5, 0.5)
					blade.Position = UDim2.fromScale(hub.x / sprite.w, hub.y / sprite.h)
					blade.Size = UDim2.fromScale(SPRITES.blades.w / sprite.w, SPRITES.blades.h / sprite.h)
					blade.Visible = true
					table.insert(sailsAndSmoke, { blade = blade, phase = i * 37, px = 0, py = 0 })
				end
				for i, chimney in smoke or {} do
					for p = 0, 1 do
						local puff = Screen.frame(copy, {
							Name = "ChimneySmoke",
							AnchorPoint = Vector2.new(0.5, 1),
							BackgroundTransparency = 0,
							BackgroundColor3 = Color3.fromHex("#EEEAF2"),
							ZIndex = 1,
						})
						table.insert(sailsAndSmoke, {
							puff = puff,
							phase = p * 0.5 + i * 0.23,
							px = chimney.x / sprite.w,
							py = chimney.y / sprite.h,
						})
					end
				end
			end
		elseif rail then
			layer.attach = function(copy)
				local train = image(copy, SPRITES.train, 1)
				train.Name = "ValleyTrain"
				train.Size = UDim2.fromScale(SPRITES.train.w / sprite.w, SPRITES.train.h / sprite.h)
				train.Visible = true
				-- Soft steam puffs that leave the locomotive's stack and trail back over the carriages.
				local steam = {}
				for i = 1, 5 do
					steam[i] = Screen.frame(copy, {
						Name = "TrainSteam",
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						BackgroundColor3 = Color3.fromHex(if i % 2 == 0 then "#F4EFF6" else "#FFFBF2"),
						ZIndex = 2,
					})
				end
				table.insert(trains, { label = train, row = rail, w = sprite.w, h = sprite.h, steam = steam })
			end
		elseif loops then
			local water = meta.water and meta.water[entry.sprite]
			layer.attach = function(copy)
				for _, spec in loops do
					local strip = SPRITES[spec.sprite]
					local fw = strip.w / spec.frames
					local label = image(copy, strip, copy.ZIndex)
					label.Name = spec.name
					label.ImageRectSize = Vector2.new(fw, strip.h)
					label.AnchorPoint = Vector2.new(spec.ax or 0, spec.ay or 0)
					label.Position = UDim2.fromScale(spec.x / sprite.w, spec.y / sprite.h)
					label.Size = UDim2.fromScale(fw / sprite.w, strip.h / sprite.h)
					label.Visible = true
					table.insert(frameLoops, {
						label = label,
						parent = copy,
						strip = strip,
						fw = fw,
						frames = spec.frames,
						fps = spec.fps,
						phase = spec.phase or 0,
						frame = -1,
					})
				end
				if water then
					attachWater(copy, sprite, water)
				end
			end
		elseif entry.sprite == "pond" then
			local pond = meta.pondRipple or { x = 196, y = meta.pondGround + 50, rx = 110, ry = 26 }
			layer.attach = function(copy)
				local random = Random.new(31)
				for i = 1, 6 do
					local angle = random:NextNumber(0, math.pi * 2)
					local radius = random:NextNumber(0.1, 0.75)
					local ripple = Screen.frame(copy, {
						Name = "PondRipple",
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						BackgroundColor3 = Color3.fromHex("#C9FBEF"),
						ZIndex = 1,
					})
					table.insert(ripples, {
						frame = ripple,
						x = (pond.x + math.cos(angle) * pond.rx * radius) / sprite.w,
						y = (pond.y + math.sin(angle) * pond.ry * radius) / sprite.h,
						phase = i / 6,
					})
				end
			end
		end
		table.insert(layers, layer)
	end

	local function copyAt(layer: Layer, index: number): ImageLabel
		local copy = layer.copies[index]
		if not copy then
			copy = image(
				worldParents[layer.entry.world or ""] or planes,
				layer.sprite,
				math.round(layer.entry.z * 10)
			)
			copy.Name = layer.entry.sprite
			layer.copies[index] = copy
			if layer.attach then
				layer.attach(copy)
			end
		end
		return copy
	end

	local function hideFrom(layer: Layer, from: number)
		for i = from, layer.used do
			local copy = layer.copies[i]
			if copy and copy.Visible then
				copy.Visible = false
			end
		end
		layer.used = from - 1
	end

	-- ---------- free effects ----------
	local function effect(name: string, color: string, z: number, gradient: NumberSequence?): Effect
		local frame = Screen.frame(fx, {
			Name = name,
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.fromHex(color),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Visible = false,
			ZIndex = z,
		})
		if gradient then
			local g = Instance.new("UIGradient")
			g.Transparency = gradient
			g.Parent = frame
		end
		return { frame = frame, x = math.huge, y = math.huge, alpha = -1, size = -1 }
	end
	local function place(e: Effect, x: number, y: number, alpha: number, w: number?, h: number?)
		alpha = quantize(alpha)
		local visible = alpha > 0
		if e.frame.Visible ~= visible then
			e.frame.Visible = visible
		end
		if not visible then
			e.alpha = 0
			return
		end
		if alpha ~= e.alpha then
			e.alpha = alpha
			e.frame.BackgroundTransparency = 1 - alpha
		end
		x, y = math.round(x), math.round(y)
		if x ~= e.x or y ~= e.y then
			e.x, e.y = x, y
			e.frame.Position = UDim2.fromOffset(x, y)
		end
		if w then
			local size = w * 4096 + (h or w)
			if size ~= e.size then
				e.size = size
				e.frame.Size = UDim2.fromOffset(w, h or w)
			end
		end
	end

	local fireflies: { Effect } = {}
	for i = 1, 14 do
		fireflies[i] = effect("Firefly", if i % 3 == 0 then "#FFF6C0" else "#FFE070", 85)
	end
	local leaves: { Effect } = {}
	for i = 1, 10 do
		leaves[i] =
			effect("Leaf", if i % 3 == 0 then "#A9E07A" elseif i % 3 == 1 then "#4BA54C" else "#74C25A", 92)
	end
	-- ---------- the valley's living sky (~280 m - 1,050 m) ----------
	-- Drawn inside the valley world, so it sits in front of the valley plane but behind Leafcrown's
	-- treetop hems (5.6 / 6.55), the near cumulus and the sunbeams, and sinks beneath the rising cloud deck
	-- with the rest of the valley. Balloons, kites and bird flocks keep their own parallax as the climb rises (a vertical
	-- wrap, always off screen, brings each one round again). The red biplane cruises the upper sky in front of
	-- every cloud (SkyFront). All of it stays strictly below 1,000 m: it is gone by ~980 m (c 846).
	local life = Screen.frame(valleyWorld, { Name = "ValleyLife", Size = UDim2.fromScale(1, 1), ZIndex = 55 })
	-- The valley sprite paints its own foreground forest; the living sky is clipped just above that tree line
	-- (TREELINE art rows over the valley's bottom edge), so balloons and kites dip behind the trees.
	life.ClipsDescendants = true
	local TREELINE = (meta.treeline and meta.treeline.valley) or 44
	local valleyEntry: Entry? = nil
	for _, entry in SceneArt.layout :: { Entry } do
		if entry.sprite == "valley" then
			valleyEntry = entry
		end
	end
	local function lifeSprite(name: string, z: number): ImageLabel
		local label = image(life, SPRITES[name], z)
		label.Name = name
		label.AnchorPoint = Vector2.new(0.5, 1)
		return label
	end
	local function lifeFrame(name: string, color: string, z: number): Frame
		return Screen.frame(life, {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.fromHex(color),
			Visible = false,
			ZIndex = z,
		})
	end
	-- Balloons keep to the side sky lanes (left 6-28%, right 72-94% of the width), so the central play corridor
	-- (32-68%: mascot, prompt card, reveal banner) stays clear. f: parallax (how fast it passes as the climb
	-- rises; near balloons are larger and faster, far ones smaller and slower), o: phase (art px, staggered so
	-- balloons sharing a lane never stack), lane: the span its centre sways across, sway: rad/s, bob: phase.
	local BALLOONS = {
		{ sprite = "balloonCoral", f = 0.92, o = 20, lane = { 0.08, 0.24 }, sway = 0.07, bob = 0.3 },
		{ sprite = "balloonViolet", f = 0.78, o = 95, lane = { 0.74, 0.9 }, sway = 0.06, bob = 1.6 },
		{ sprite = "balloonPastel", f = 0.62, o = 160, lane = { 0.12, 0.28 }, sway = 0.045, bob = 2.9 },
		{ sprite = "balloonA", f = 0.56, o = 60, lane = { 0.72, 0.86 }, sway = 0.04, bob = 4.2 },
		{ sprite = "balloonEmerald", f = 0.95, o = 330, lane = { 0.76, 0.94 }, sway = 0.08, bob = 5.1 },
		{ sprite = "balloonCrimson", f = 0.9, o = 174, lane = { 0.06, 0.22 }, sway = 0.075, bob = 0.9 },
		{ sprite = "balloonAmber", f = 0.5, o = 0, lane = { 0.14, 0.28 }, sway = 0.035, bob = 3.6 },
		{ sprite = "balloonSunrise", f = 0.52, o = 218, lane = { 0.72, 0.86 }, sway = 0.035, bob = 2.2 },
	}
	local CORRIDOR = { 0.32, 0.68 }
	local KITES = {
		{ sprite = "kiteCoral", f = 0.82, o = 45, xs = -0.16, lean = 1, tail = { "#F2788A", "#FFC29A" } },
		{ sprite = "kiteCyan", f = 0.86, o = 135, xs = 0.12, lean = -1, tail = { "#56CAD8", "#FFB450" } },
		{ sprite = "kiteGold", f = 0.8, o = 205, xs = 0.34, lean = 1, tail = { "#F6D050", "#F6A848" } },
	}
	-- V-formation flocks glide in from a screen edge along a side lane, wheel round short of the corridor and
	-- fly back out (lane -1 left, 1 right). f / o: parallax and staggered height, speed: art px per second,
	-- phase: where in the out-and-back cycle it starts, n: birds, far: the smaller distant bird.
	local FLOCKS = {
		{ f = 0.7, o = 30, lane = -1, speed = 9, phase = 0.1, n = 4 },
		{ f = 0.6, o = 120, lane = 1, speed = 6, phase = 0.62, n = 4 },
		{ f = 0.84, o = 185, lane = -1, speed = 12, phase = 1.36, n = 4 },
		{ f = 0.5, o = 170, lane = 1, speed = 5, phase = 0.3, n = 5, far = true },
		{ f = 0.88, o = 250, lane = -1, speed = 11, phase = 1.2, n = 6 },
		{ f = 0.55, o = 330, lane = 1, speed = 6, phase = 0.8, n = 5, far = true },
		{ f = 0.76, o = 310, lane = 1, speed = 9, phase = 1.6, n = 4 },
	}
	-- A V: the leader in front, then pairs trailing back on alternate wings (art px; x is behind the leader).
	local function formation(n: number, far: boolean?): { { number } }
		local scale = if far then 0.72 else 1
		local list = { { 0, 0 } }
		for j = 2, n do
			local rank = j // 2
			local side = if j % 2 == 0 then -1 else 1
			table.insert(
				list,
				{ -rank * 6 * scale, (side * rank * 2.4 + (if j % 3 == 0 then 0.6 else 0)) * scale }
			)
		end
		return list
	end
	local KITE_TAIL, PLANE_TRAIL = 7, 12
	local balloonLabels: { ImageLabel } = {}
	for i, spec in BALLOONS do
		balloonLabels[i] = lifeSprite(spec.sprite, if spec.f >= 0.75 then 3 else 2)
	end
	-- Kites fly free (no strings): the diamond and its waving ribbon tail.
	local kiteParts: { { kite: ImageLabel, tail: { Frame } } } = {}
	for i, spec in KITES do
		local tail = {}
		for j = 1, KITE_TAIL do
			tail[j] = lifeFrame("KiteTail", spec.tail[1 + j % 2], 5)
		end
		kiteParts[i] = { kite = lifeSprite(spec.sprite, 6), tail = tail }
	end
	local flockBirds: { { ImageLabel } } = {}
	local formations: { { { number } } } = {}
	for i, spec in FLOCKS do
		flockBirds[i] = {}
		formations[i] = formation(spec.n, spec.far)
		local sprite = if spec.far then "skyBirdFar" else "skyBird"
		for j = 1, spec.n do
			local bird = lifeSprite(sprite, if spec.far then 4 else 7)
			bird.Name = "FlockBird"
			bird.ImageRectSize = Vector2.new(SPRITES[sprite].w / 2, SPRITES[sprite].h)
			flockBirds[i][j] = bird
		end
	end
	-- ---------- distant flocks over the mountain valleys (~1,000 m - 3,200 m) ----------
	-- Small far V-formations in the back world (in front of the massif, behind the cloud deck, its cliffs and
	-- the airliners), gliding out and back along the side lanes like the valley's flocks, clear of the central
	-- corridor. y: screen fraction of the flock's line at 1,000 m (c 855), f: art rows it sinks per unit of c.
	local MOUNTAIN_FLOCKS = {
		{ y = 0.3, f = 0.08, lane = -1, speed = 4, phase = 0.4, n = 4 },
		{ y = 0.38, f = 0.05, lane = 1, speed = 3, phase = 1.1, n = 4 },
		{ y = 0.26, f = 0.1, lane = 1, speed = 5, phase = 0.2, n = 4 },
		{ y = 0.44, f = 0.06, lane = -1, speed = 3.5, phase = 1.5, n = 4 },
	}
	local mountainFlocks = Screen.frame(mountainBack, {
		Name = "MountainFlocks",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 39,
	})
	local mountainBirds: { { ImageLabel } } = {}
	local mountainShapes: { { { number } } } = {}
	for i, spec in MOUNTAIN_FLOCKS do
		mountainBirds[i] = {}
		mountainShapes[i] = formation(spec.n, true)
		for j = 1, spec.n do
			local bird = image(mountainFlocks, SPRITES.skyBirdFar, 1)
			bird.Name = "MountainBird"
			bird.AnchorPoint = Vector2.new(0.5, 1)
			bird.ImageRectSize = Vector2.new(SPRITES.skyBirdFar.w / 2, SPRITES.skyBirdFar.h)
			mountainBirds[i][j] = bird
		end
	end
	local biplane = image(skyFront, SPRITES.biplane, 9)
	biplane.Name = "Biplane"
	biplane.AnchorPoint = Vector2.new(0.5, 1)
	biplane.ImageRectSize = Vector2.new(SPRITES.biplane.w / 2, SPRITES.biplane.h)
	local planeTrail: { Frame } = {}
	for j = 1, PLANE_TRAIL do
		planeTrail[j] = Screen.frame(skyFront, {
			Name = "BiplaneTrail",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			Visible = false,
			ZIndex = 8,
		})
	end
	local twinkles: { Effect } = {}
	for i = 1, 16 do
		twinkles[i] =
			effect("Twinkle", if i % 4 == 0 then "#FFE9B0" elseif i % 4 == 1 then "#CFE9FF" else "#FFFFFF", 6)
	end
	local meteor = effect("ShootingStar", "#F2FAFF", 7, NumberSequence.new(1, 0))
	meteor.frame.Rotation = 22

	-- Deterministic per-effect seeds.
	local function seed(i: number, salt: number): number
		local h = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
		return h - math.floor(h)
	end

	-- Guarded property writes (a value is only written when it changes).
	local function setVisible(gui: GuiObject, on: boolean)
		if gui.Visible ~= on then
			gui.Visible = on
		end
	end
	local function setPosition(gui: GuiObject, position: UDim2)
		if gui.Position ~= position then
			gui.Position = position
		end
	end
	local function setSize(gui: GuiObject, size: UDim2)
		if gui.Size ~= size then
			gui.Size = size
		end
	end
	local function setAlpha(frame: Frame, alpha: number)
		local transparency = 1 - quantize(alpha)
		if frame.BackgroundTransparency ~= transparency then
			frame.BackgroundTransparency = transparency
		end
		setVisible(frame, transparency < 1)
	end
	-- Bottom edge (art rows from the top of the screen) of a sky-life element passing with parallax f; the
	-- wrap happens 30 rows above the screen and 40 below it, so nothing ever pops in view.
	local function passing(c: number, f: number, o: number, rows: number): number
		return (c * f - o) % (rows + 70) - 30
	end
	-- One V-formation on its out-and-back side-lane path (lane -1 left, 1 right; speed in art px per second):
	-- it glides in from the screen edge, wheels round short of the central corridor and flies back out,
	-- flapping in bursts between glides. The path is an eased triangle wave, so the flock slows into each turn
	-- while its V narrows and mirrors smoothly. base: the leader's bottom edge (screen px). Each bird is
	-- positioned, flapped and shown here; paint(bird, its bottom edge) sets its colour and transparency.
	local function flyFlock(
		birds: { ImageLabel },
		shape: { { number } },
		sprite: Sprite,
		spec: { lane: number, speed: number, phase: number },
		base: number,
		i: number,
		width: number,
		height: number,
		t: number,
		paint: (ImageLabel, number) -> ()
	)
		local birdW, birdH = sprite.w / 2, sprite.h
		local spread = (-shape[#shape][1] + birdW) * k
		local outer = if spec.lane < 0 then -0.12 * width else 1.12 * width
		local inner = if spec.lane < 0
			then width * CORRIDOR[1] - spread - 2 * k
			else width * CORRIDOR[2] + spread + 2 * k
		local length = math.max(1, math.abs(inner - outer))
		local cycle = (t * spec.speed * k / length + spec.phase) % 2
		local tri = if cycle < 1 then cycle else 2 - cycle
		local lead = outer + (inner - outer) * tri * tri * (3 - 2 * tri)
		-- Heading (+1 right, -1 left), easing through 0 at each turn so the V folds over instead of jumping.
		local inward = if spec.lane < 0 then 1 else -1
		local heading = (if cycle < 1 then inward else -inward) * math.min(1, 6 * tri * (1 - tri) * 1.2)
		for j, bird in birds do
			local offset = shape[j]
			local bx = lead + heading * offset[1] * k
			local by = base + offset[2] * k + math.round(math.sin(t * 1.3 + j * 1.7 + i)) * k
			local beat = (t * 0.35 + i * 0.3 + j * 0.13) % 1
			local frame = if beat < 0.45 then math.floor(t * 7 + j + i * 0.5) % 2 else 0
			local offsetX = sprite.x + frame * birdW
			if bird.ImageRectOffset.X ~= offsetX then
				bird.ImageRectOffset = Vector2.new(offsetX, sprite.y)
			end
			setVisible(bird, by > 0 and by - 4 * k < height and bx > -birdW * k and bx < width + birdW * k)
			setSize(bird, UDim2.fromOffset(birdW * k, birdH * k))
			setPosition(bird, UDim2.fromOffset(math.round(bx), math.round(by)))
			paint(bird, by)
		end
	end
	-- Distant flocks over the mountain valleys: in from ~990 m, gone by ~3,200 m (c 1153), dusk-tinted.
	local mountainAlpha = -1
	local mountainTint: Color3? = nil
	local function updateMountainFlocks(width: number, height: number, c: number, t: number)
		local weight = quantize(smooth((c - 850) / 20) * (1 - smooth((c - 1131) / 22)))
		setVisible(mountainFlocks, weight > 0)
		if weight <= 0 then
			return
		end
		local tint = sample(TINTS.dusk, c, 1)
		local refresh = weight ~= mountainAlpha or tint ~= mountainTint
		mountainAlpha, mountainTint = weight, tint
		local function paint(bird: ImageLabel)
			if refresh then
				bird.ImageTransparency = 1 - weight
				bird.ImageColor3 = tint
			end
		end
		local rows = height / k
		for i, spec in MOUNTAIN_FLOCKS do
			local base = math.round(rows * spec.y + (c - 855) * spec.f) * k
			flyFlock(
				mountainBirds[i],
				mountainShapes[i],
				SPRITES.skyBirdFar,
				spec,
				base,
				i,
				width,
				height,
				t,
				paint
			)
		end
	end
	local lifeAlpha = -1
	local lifeTint: Color3? = nil
	local function updateLife(width: number, height: number, anchor: number, c: number, t: number)
		-- Balloons, kites and flocks fade out over ~920 - 980 m (c 820 - 846), sinking under the cloud deck.
		local weight = quantize(smooth((c - 505) / 35) * (1 - smooth((c - 820) / 26)))
		-- The biplane keeps to the village and foothills: gone by ~980 m (c 836 ~ 955 m, c 846 ~ 980 m).
		local planeWeight = quantize(weight * (1 - smooth((c - 836) / 12)))
		setVisible(life, weight > 0)
		setVisible(skyFront, planeWeight > 0)
		if weight <= 0 then
			return
		end
		local treeline = height
		if valleyEntry then
			treeline =
				math.clamp(math.round(anchor + (c * valleyEntry.f - valleyEntry.o - TREELINE) * k), 0, height)
			setSize(life, UDim2.new(1, 0, 0, treeline))
		end
		-- Sinking toward the trees, an element dissolves before the clip could cut it.
		local function sink(bottom: number, h: number): number
			return math.clamp((treeline + 0.4 * h - bottom) / (0.4 * h + 6 * k), 0, 1)
		end
		local rows = height / k
		-- The valley's evening warmth on every sprite, and the zone fade on the whole layer.
		local tint = sample(TINTS.valley, c, 1)
		local refresh = weight ~= lifeAlpha or tint ~= lifeTint
		lifeAlpha, lifeTint = weight, tint
		local function paint(label: ImageLabel, fade: number?)
			local transparency = 1 - quantize(weight * (fade or 1))
			if label.ImageTransparency ~= transparency then
				label.ImageTransparency = transparency
			end
			if refresh then
				label.ImageColor3 = tint
			end
		end
		-- Hot-air balloons: sway slowly to and fro across their side lane (near ones faster) with a gentle
		-- whole-pixel bob; the whole envelope always stays outside the central corridor.
		for i, spec in BALLOONS do
			local label = balloonLabels[i]
			local sprite = SPRITES[spec.sprite]
			local w, h = sprite.w * k, sprite.h * k
			local bottom = (
				passing(c, spec.f, spec.o, rows) + math.round(math.sin(t * 0.5 + spec.bob * 2) * 2)
			) * k
			local a, b = spec.lane[1], spec.lane[2]
			local x = width * (a + (b - a) * (0.5 + 0.5 * math.sin(t * spec.sway + spec.bob * 1.3)))
			if b <= 0.5 then
				x = math.min(x, width * CORRIDOR[1] - w / 2)
			else
				x = math.max(x, width * CORRIDOR[2] + w / 2)
			end
			setVisible(label, bottom > 0 and bottom - h < height)
			setSize(label, UDim2.fromOffset(w, h))
			setPosition(label, UDim2.fromOffset(math.round(x), math.round(bottom)))
			paint(label, sink(bottom, h))
		end
		-- Diamond kites hovering and dipping in the breeze with waving ribbon tails (no strings).
		for i, spec in KITES do
			local parts = kiteParts[i]
			local sprite = SPRITES[spec.sprite]
			local w, h = sprite.w * k, sprite.h * k
			local x = width * (0.5 + spec.xs) + math.sin(t * 0.6 + i * 2) * 8 * k
			local bottom = (passing(c, spec.f, spec.o, rows) + math.round(math.sin(t * 0.9 + i) * 3)) * k
			local fade = sink(bottom, h)
			local on = fade > 0 and bottom > -40 * k and bottom - h < height + 40 * k
			setVisible(parts.kite, on and bottom > 0 and bottom - h < height)
			setSize(parts.kite, UDim2.fromOffset(w, h))
			setPosition(parts.kite, UDim2.fromOffset(math.round(x), math.round(bottom)))
			paint(parts.kite, fade)
			local tipY = bottom - k
			-- Tail: a ribbon of alternating bows trailing below the tip, each lagging the one before in a
			-- travelling wave that grows toward the free end.
			for j, bow in parts.tail do
				local wave = math.sin(t * 3.2 - j * 0.8 + i) * math.min(j, 5) * 0.7 * k
				local bx = x + wave - spec.lean * j * 0.8 * k
				setPosition(bow, UDim2.fromOffset(math.round(bx), math.round(tipY + (j * 2 + 1) * k)))
				setSize(bow, UDim2.fromOffset((if j % 2 == 0 then 3 else 2) * k, 2 * k))
				setAlpha(bow, if on then weight * fade else 0)
			end
		end
		-- Bird flocks: V formations gliding in from a screen edge along their side lane, wheeling round short of
		-- the central corridor and flying back out, flapping in bursts between glides. The out-and-back path is
		-- an eased triangle wave, so the flock slows into each turn while its V narrows and mirrors smoothly.
		local function paintBird(bird: ImageLabel, by: number)
			paint(bird, sink(by, 4 * k))
		end
		for i, spec in FLOCKS do
			local sprite = SPRITES[if spec.far then "skyBirdFar" else "skyBird"]
			local base = passing(c, spec.f, spec.o, rows) * k
			flyFlock(flockBirds[i], formations[i], sprite, spec, base, i, width, height, t, paintBird)
		end
		-- The red biplane cruises the upper sky left to right with a spinning propeller and a dotted white
		-- exhaust trail: each dot stays where it was puffed out and fades.
		local planeW, planeH = SPRITES.biplane.w / 2 * k, SPRITES.biplane.h * k
		-- It flies high in the open sky: its centre ~18.5% of the way down the screen (~17-20% with the bob),
		-- well clear of the ground. SkyFront covers the whole screen (IgnoreGuiInset), and its AbsolutePosition
		-- reads minus the topbar inset (GuiService:GetGuiInset()), so that inset is the safe-area floor: the
		-- whole plane always stays below Roblox's top-left buttons.
		local inset = math.max(0, -skyFront.AbsolutePosition.Y)
		local cruise = math.max(height * 0.185, inset + planeH / 2 + 4 * k)
		local function planeAt(time: number): (number, number)
			local u = (time / 30 + 0.35) % 1
			return -planeW + u * (width + 2 * planeW), cruise + math.sin(time * 0.45) * 3 * k
		end
		local px, py = planeAt(t)
		local prop = math.floor(t * 14) % 2
		local propX = SPRITES.biplane.x + prop * SPRITES.biplane.w / 2
		if biplane.ImageRectOffset.X ~= propX then
			biplane.ImageRectOffset = Vector2.new(propX, SPRITES.biplane.y)
		end
		setVisible(biplane, planeWeight > 0)
		setSize(biplane, UDim2.fromOffset(planeW, planeH))
		setPosition(biplane, UDim2.fromOffset(math.round(px), math.round(py + planeH / 2)))
		paint(biplane, if weight > 0 then planeWeight / weight else 0)
		local INTERVAL = 0.3 -- ~4 art px of flight between puffs: a dotted line, not a smear
		local emitted = math.floor(t / INTERVAL)
		for j, dot in planeTrail do
			local te = (emitted - j + 1) * INTERVAL
			local age = t - te
			local dx, dy = planeAt(te)
			local fade = 1 - age / (PLANE_TRAIL * INTERVAL)
			-- Puffs swell from 1 to 2 art px, then fade as they drift a little upward.
			local puff = if j == 1 then k else 2 * k
			setPosition(
				dot,
				UDim2.fromOffset(math.round(dx - planeW / 2 + 2 * k), math.round(dy + k - age * 0.5 * k))
			)
			setSize(dot, UDim2.fromOffset(puff, puff))
			setAlpha(dot, if dx < px then 0.95 * fade * planeWeight else 0)
		end
	end
	-- A sample along a water path ({ x, y, half, onWater } points) at u in 0..1.
	local function pathAt(path: { { number } }, u: number): (number, number, number, boolean)
		local n = #path
		local f = u * (n - 1) + 1
		local i = math.clamp(math.floor(f), 1, n - 1)
		local a, b = path[i], path[i + 1]
		local s = f - i
		return a[1] + (b[1] - a[1]) * s,
			a[2] + (b[2] - a[2]) * s,
			a[3] + (b[3] - a[3]) * s,
			(if s < 0.5 then a[4] else b[4]) == 1
	end
	local function updateWater(t: number)
		for _, set in waterSets do
			if not set.host.Visible then
				continue
			end
			local d, sw, sh = set.data, set.sw, set.sh
			local function at(frame: Frame, x: number, y: number)
				setPosition(frame, UDim2.fromScale(math.round(x) / sw, math.round(y) / sh))
			end
			for i, ripple in set.ripples do
				local onRiver = i <= RIPPLES_RIVER
				local count = if onRiver then RIPPLES_RIVER else RIPPLES_OUTFLOW
				local j = if onRiver then i else i - RIPPLES_RIVER
				local u = (t * (if onRiver then 0.04 else 0.11) + (j - 1) / count + seed(i, 21) * 0.03) % 1
				local x, y, half, wet = pathAt(if onRiver then d.river else d.outflow, u)
				x += (seed(i, 22) - 0.5) * half * 1.1
				local depth = if onRiver then math.clamp((y - 86) / 110, 0, 1) else 0.35
				at(ripple, x, y)
				setSize(ripple, UDim2.fromOffset(math.round(1 + depth * 3) * k, k))
				local fadeIn = math.min(1, u * 8, (1 - u) * 8) * (0.6 + 0.4 * math.sin(t * 2 + i))
				setAlpha(ripple, if wet then 0.8 * fadeIn else 0)
			end
			for i, sparkle in set.sparkles do
				local spot = d.sparkles[i]
				-- Always a soft glint, flaring bright now and then.
				local glow = (0.5 + 0.5 * math.sin(t * (1.6 + seed(i, 23) * 2.2) + i * 2.3)) ^ 3 * 0.85 + 0.15
				at(sparkle, spot[1], spot[2])
				local size = if glow > 0.85 and i % 4 == 0 then 2 * k else k
				setSize(sparkle, UDim2.fromOffset(size, size))
				setAlpha(sparkle, glow)
			end
			local pool = d.pool
			for i, bubble in set.foam do
				local u = (t * 0.7 + i / FOAM) % 1
				local angle = i * 1.9
				at(
					bubble,
					pool.x + math.cos(angle) * pool.w * 0.35 * (0.3 + u * 0.7),
					pool.y + math.sin(angle) * 1.5 * u - u
				)
				local size = math.round(1 + u * 2.5) * k
				setSize(bubble, UDim2.fromOffset(size, size))
				setAlpha(bubble, 0.95 * (1 - u))
			end
			local fall = d.fall
			for i, streak in set.streaks do
				local v = (t * 1.1 + i / STREAKS + seed(i, 24) * 0.2) % 1
				local x = fall.x + 2 + (i - 1) * (fall.w - 5) / (STREAKS - 1) + seed(i, 25) * 2
				at(streak, x, fall.y + 3 + v * (fall.h - 8))
				setSize(streak, UDim2.fromOffset(k, 5 * k))
				setAlpha(streak, 0.75 * math.sin(v * math.pi))
			end
		end
	end

	local function updateEffects(width: number, height: number, anchor: number, c: number, t: number)
		-- (Sunbeams are dithered pixel planes, sunbeamA/B, whose alpha shimmers via their sway.)
		-- Fireflies drift over the pond bank (world-anchored, parallax 1).
		local low = 1 - smooth((c - 140) / 100)
		for i, fly in fireflies do
			local bx, by = seed(i, 1), seed(i, 2)
			local x = width * (0.12 + bx * 0.76) + math.sin(t * (0.5 + bx) + i) * 14 * k
			local y = anchor + (c - 10 - by * 120) * k + math.cos(t * (0.4 + by) + i * 2) * 8 * k
			local glow = 0.5 + 0.5 * math.sin(t * (1.6 + bx * 2) + i * 3)
			place(fly, x, y, if low > 0 then (0.25 + 0.75 * glow) * low else 0, k, k)
		end
		-- Leaves tumble down through the canopy band.
		local canopyWeight = smooth((c - 200) / 80) * (1 - smooth((c - 520) / 80))
		for i, leaf in leaves do
			local bx, by = seed(i, 3), seed(i, 4)
			local fall = (by * height + t * (14 + bx * 10) * k + c * k) % (height + 40) - 20
			local x = width * bx + math.sin(t * 1.3 + i) * 10 * k
			leaf.frame.Rotation = math.sin(t * 2 + i) * 40
			place(leaf, x, fall, if canopyWeight > 0 then 0.9 * canopyWeight else 0, 2 * k, k)
		end
		updateLife(width, height, anchor, c, t)
		updateWater(t)
		updateMountainFlocks(width, height, c, t)

		-- Twinkling stars and a shooting star in the stratosphere.
		local space = smooth((c - 1600) / 400)
		for i, star in twinkles do
			local bx, by = seed(i, 6), seed(i, 7)
			local y = (by * height + c * 0.05 * k) % height
			local glow = 0.5 + 0.5 * math.sin(t * (1.2 + bx * 2.4) + i * 2.1)
			local size = if i % 5 == 0 then 2 * k else k
			place(star, width * bx, y, if space > 0 then glow * space else 0, size, size)
		end
		local period = t % 11
		local p = math.clamp((period - 4) / 0.9, 0, 1)
		local streak = if p > 0 and p < 1 then math.sin(p * math.pi) else 0
		place(
			meteor,
			width * (0.55 + p * 0.3 + seed(math.floor(t / 11), 8) * 0.1),
			height * (0.08 + p * 0.18),
			if space > 0 then streak * space else 0,
			60 * k / 3,
			math.max(1, math.floor(k / 2))
		)

		-- Windmill sails and chimney smoke, valley train, pond ripples (children of their planes).
		for _, anim in sailsAndSmoke do
			if anim.blade then
				anim.blade.Rotation = (t * 34 + anim.phase) % 360
			elseif anim.puff then
				local u = (t * 0.22 + anim.phase) % 1
				local puff = anim.puff
				puff.Position = UDim2.new(anim.px, (u * 6 + math.sin(u * 6) * 2) * k, anim.py, -u * 22 * k)
				local s = math.round((1.5 + u * 3.5) * k)
				puff.Size = UDim2.fromOffset(s, s)
				puff.BackgroundTransparency = 0.25 + u * 0.75
			end
		end
		local trainSprite = SPRITES.train
		for _, train in trains do
			local u = (t * 0.018) % 1.1 - 0.05
			train.label.Position = UDim2.fromScale(u, (train.row + 1) / train.h)
			-- Chuff: puffs leave the stack (sprite x 15.5) in a steady beat, drift back and up, swell and fade.
			local stackX = u + 15.5 / train.w
			local stackY = (train.row + 1 - trainSprite.h) / train.h
			for i, puff in train.steam do
				local beat = (t * 0.9 + i / #train.steam) % 1
				local s = math.max(1, math.round((1 + beat * 2.6) * k))
				puff.Position =
					UDim2.new(stackX, -(beat * 9 + math.sin(beat * 5 + i)) * k, stackY, -(1 + beat * 6) * k)
				puff.Size = UDim2.fromOffset(s, s)
				puff.BackgroundTransparency = 0.15 + beat * 0.85
			end
		end
		for _, loop in frameLoops do
			local host = loop.parent
			if host.Visible then
				local frame = math.floor(t * loop.fps + loop.phase) % loop.frames
				if frame ~= loop.frame then
					loop.frame = frame
					loop.label.ImageRectOffset = Vector2.new(loop.strip.x + frame * loop.fw, loop.strip.y)
				end
				if loop.label.ImageColor3 ~= host.ImageColor3 then
					loop.label.ImageColor3 = host.ImageColor3
				end
				if loop.label.ImageTransparency ~= host.ImageTransparency then
					loop.label.ImageTransparency = host.ImageTransparency
				end
			end
		end
		for _, ripple in ripples do
			local u = (t * 0.35 + ripple.phase) % 1
			ripple.frame.Position = UDim2.fromScale(ripple.x, ripple.y)
			ripple.frame.Size = UDim2.fromOffset(math.round((2 + u * 10) * k), k)
			ripple.frame.BackgroundTransparency = 0.3 + u * 0.7
		end
	end

	local function updateLayer(
		layer: Layer,
		width: number,
		height: number,
		anchor: number,
		c: number,
		t: number
	)
		local entry, sprite = layer.entry, layer.sprite
		local alpha = showAlpha(entry.show, c)
		if entry.sway then
			alpha *= 0.72 + 0.28 * math.sin(t * 0.55 + entry.sway * 2)
		end
		alpha = quantize(alpha)
		local w, h = sprite.w * k, sprite.h * k
		local bottom: number
		if entry.special == "earth" then
			local e = SceneArt.earth :: any
			bottom = height
				+ (e.sink + math.max(0, e.rise - c) * e.riseRate + math.max(0, c - e.drift) * e.driftRate)
					* k
		elseif entry.special == "sky" then
			bottom = height * (entry.y or 0) + h + math.max(0, SceneArt.SKY_RISE - c) * entry.f * k
		elseif entry.special == "stars" then
			bottom = 0
		else
			bottom = anchor + (c * entry.f - entry.o) * k
			if entry.deck then
				-- The cloud deck rolls in: below DECK.to it sits lower by (1 - progress) of the lift that puts its
				-- first painted row exactly on the screen's bottom edge at DECK.from, and eases up into place.
				local lift = math.max(
					0,
					height / k - (anchor / k + DECK.from * entry.f - entry.o - sprite.h + entry.deck)
				)
				bottom += (1 - smooth((c - DECK.from) / (DECK.to - DECK.from))) * lift * k
			end
		end
		if entry.bob then
			-- A slow float (hot-air balloons): up to 2 art px, whole pixels only.
			bottom += math.round(math.sin(t * 0.55 + entry.bob * 2) * 2) * k
		end
		bottom = math.round(bottom)
		if alpha <= 0 or (entry.special ~= "stars" and (bottom <= 0 or bottom - h >= height)) then
			hideFrom(layer, 1)
			return
		end

		local tint = if entry.tint then sample(TINTS[entry.tint], c, 1) else nil
		local positions: { Vector2 } = {}
		if entry.special == "stars" then
			local offsetY = math.round(c * entry.f * k) % h
			local y = offsetY
			while y - h < height do
				local x = 0
				while x < width do
					table.insert(positions, Vector2.new(x, y))
					x += w
				end
				y += h
			end
		elseif entry.tile then
			local shift = entry.x * k + (if entry.drift then motionTime * entry.drift * k else 0)
			local x = (shift % w) - w
			while x < width do
				table.insert(positions, Vector2.new(x, bottom))
				x += w
			end
		else
			local left
			if entry.xs then
				left = width * (0.5 + entry.xs) - w / 2
				if entry.drift then
					left = (left + motionTime * entry.drift * k + w) % (width + w) - w
				end
				if entry.sway then
					left += math.sin(motionTime * 0.21 + entry.sway) * 8 * k
				end
			else
				left = entry.ax * width - entry.ax * w + entry.x * k
			end
			table.insert(positions, Vector2.new(math.round(left), bottom))
		end

		local alphaChanged = alpha ~= layer.alpha
		local tintChanged = tint ~= nil and tint ~= layer.tint
		layer.alpha = alpha
		if tint then
			layer.tint = tint
		end
		for i, position in positions do
			local copy = copyAt(layer, i)
			local fresh = not copy.Visible or i > layer.used
			if not copy.Visible then
				copy.Visible = true
			end
			local size = UDim2.fromOffset(w, h)
			if copy.Size ~= size then
				copy.Size = size
			end
			local target = UDim2.fromOffset(math.round(position.X), position.Y)
			if copy.Position ~= target then
				copy.Position = target
			end
			if alphaChanged or fresh then
				copy.ImageTransparency = 1 - alpha
			end
			if tint and (tintChanged or fresh) then
				copy.ImageColor3 = tint
			end
		end
		local count = #positions
		if count < layer.used then
			hideFrom(layer, count + 1)
		end
		layer.used = count
	end

	-- Pool every copy a plane can need at this viewport up front, so climbing never creates GUI.
	local pooledWidth, pooledHeight, pooledK = 0, 0, 0
	local function ensurePools(width: number, height: number)
		if width == pooledWidth and height == pooledHeight and k == pooledK then
			return
		end
		pooledWidth, pooledHeight, pooledK = width, height, k
		for _, layer in layers do
			local w, h = layer.sprite.w * k, layer.sprite.h * k
			local count = 1
			if layer.entry.special == "stars" then
				count = (math.ceil(height / h) + 1) * math.ceil(width / w)
			elseif layer.entry.tile then
				count = math.ceil(width / w) + 1
			end
			for i = 1, count do
				copyAt(layer, i)
			end
		end
	end

	-- The veil's clear line is a screen fraction that sweeps from above the top of the screen to its bottom
	-- over DECK.veil: clear above it, thickening to opaque over DECK.haze below it. It is painted exactly like
	-- the sky behind it (the base gradient under the sunset at its current glow), so where no far plane lies
	-- under it, it cannot be seen.
	local veilLine, veilGlow, veilStep = -1, -1, -1
	local veilTop: Color3?, veilBottom: Color3? = nil, nil
	local function updateVeil(c: number, glow: number, top: Color3, bottom: Color3)
		local line = -DECK.haze
			+ (1 + DECK.haze) * math.clamp((c - DECK.veil[1]) / (DECK.veil[2] - DECK.veil[1]), 0, 1)
		local on = c > DECK.from - 1 and line < 1
		setVisible(veil, on)
		if not on then
			return
		end
		line = math.round(line * 400) / 400
		if
			line == veilLine
			and glow == veilGlow
			and sunsetStep == veilStep
			and top == veilTop
			and bottom == veilBottom
		then
			return
		end
		veilLine, veilGlow, veilStep, veilTop, veilBottom = line, glow, sunsetStep, top, bottom
		local colors = {}
		for i, position in sunsetPositions do
			table.insert(
				colors,
				ColorSequenceKeypoint.new(position, top:Lerp(bottom, position):Lerp(sunsetColors[i], glow))
			)
		end
		veilGradient.Color = ColorSequence.new(colors)
		local times = { 0 }
		for _, u in { line, line + DECK.haze } do
			if u > times[#times] + 0.001 and u < 0.999 then
				table.insert(times, u)
			end
		end
		table.insert(times, 1)
		local points = {}
		for _, u in times do
			table.insert(points, NumberSequenceKeypoint.new(u, 1 - math.clamp((u - line) / DECK.haze, 0, 1)))
		end
		veilGradient.Transparency = NumberSequence.new(points)
	end

	local function update(
		pixels: number,
		viewportHeight: number,
		time: number,
		reduced: boolean,
		center: number?
	)
		local size = root.AbsoluteSize
		local width = size.X
		local height = if size.Y > 0 then size.Y else viewportHeight
		if width <= 0 or height <= 0 then
			return
		end
		-- Integer art scale from the height, but never so small that the centred (untiled) pond
		-- scene leaves bare sky beside it on wide or landscape-phone viewports.
		k = math.max(2, math.floor(viewportHeight / ART_ROWS + 0.5), math.ceil(width / SPRITES.pond.w))
		ensurePools(width, height)
		motionTime = if reduced then 0 else time
		local c = math.max(0, pixels) / TRACK_PER_ART
		currentC = c
		local anchor = (center or height * 0.45) + GROUND * k

		local top, bottom
		if c > UpperSky.START then
			top, bottom = upper.sky(c)
		else
			top, bottom = sample(SKY, c, 1), sample(SKY, c, 2)
		end
		if top ~= skyTop or bottom ~= skyBottom then
			skyTop, skyBottom = top, bottom
			skyGradient.Color = ColorSequence.new(top, bottom)
		end
		local glow = quantize(showAlpha(sunsetArt.show, c))
		if glow ~= sunsetAlpha then
			sunsetAlpha = glow
			sunset.BackgroundTransparency = 1 - glow
		end
		if glow > 0 then
			paintSunset(c)
		end
		sunset.Visible = glow > 0
		updateVeil(c, glow, top, bottom)
		for _, layer in layers do
			updateLayer(layer, width, height, anchor, c, motionTime)
		end
		updateEffects(width, height, anchor, c, motionTime)
		upper.update(width, height, c, motionTime, k)
	end

	return {
		root = root,
		update = update,
		-- The layer the upper sky's airliners fly in (Planes.create).
		airliners = airliners,
		-- The camera height in art pixels the scenery last drew (tests and debugging).
		height = function(): number
			return currentC
		end,
	}
end

return Scenery
