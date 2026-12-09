--!strict
-- Noillirk's one continuous 2D ascent world. There are no full-screen wallpapers. A sky gradient
-- plus pixel-art scenery planes (SceneArt, from tools/world_art/gen.js) sit at fixed world heights,
-- each with its own parallax factor:
--   Forest Pond -> Emerald Canopy -> Quilted Valley -> Snow-capped Ridges -> Starry Stratosphere.
-- The camera height in art pixels is c = track pixels / TRACK_PER_ART. A plane's bottom edge sits at
--   y = anchor + (c * f - o) * k
-- where k is the integer art-pixel scale for this viewport and anchor = mascot line + GROUND * k.
-- Small pooled effects (fireflies, ripples, leaves, birds, smoke, windmill sails, the valley
-- train and its steam, drifting balloons, aurora sway, twinkles, shooting stars) bring the planes to
-- life. Everything is a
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

local function image(parent: Instance, sprite: Sprite, z: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	local id = (SceneArt.atlases :: { string })[sprite.atlas] or ""
	local studio = select(2, pcall(function()
		return game:GetService("RunService"):IsStudio()
	end)) == true
	local localAtlas = ((SceneArt :: any).localAtlases or {})[sprite.atlas] or ""
	-- Studio playtests read a not-yet-uploaded atlas straight from Studio's content folder (probing
	-- EditableImage there logs a warning while the API is disabled); live servers use AtlasPixels.
	local content = if id == "" and not (studio and localAtlas ~= "") then embeddedAtlas(sprite.atlas) else nil
	if content then
		label.ImageContent = content
	elseif id == "" and studio then
		label.Image = localAtlas
	else
		label.Image = id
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
	-- the base sky; a multi-stop gradient on one frame, so it costs nothing per frame once settled.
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
	do
		local points = {}
		for _, stop in sunsetArt.stops do
			table.insert(points, ColorSequenceKeypoint.new(stop[1], Color3.fromHex(stop[2])))
		end
		sunsetGradient.Color = ColorSequence.new(points)
	end
	sunsetGradient.Parent = sunset
	local sunsetAlpha = -1
	-- Above 8,000 m the upper sky takes over the gradient from exactly the colour the art leaves there.
	local upper = UpperSky.create(root, sample(SKY, UpperSky.START, 1), sample(SKY, UpperSky.START, 2))

	local planes = Screen.frame(root, { Name = "Planes", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local fx = Screen.frame(root, { Name = "Effects", Size = UDim2.fromScale(1, 1), ZIndex = 3 })

	local k = 0
	local motionTime = 0
	local currentC = 0

	-- Child effects attached to every copy of a tiled plane (they scroll and tile with it).
	local sailsAndSmoke: { { blade: ImageLabel?, puff: Frame?, phase: number, px: number, py: number } } = {}
	local trains: { { label: ImageLabel, row: number, w: number, h: number, steam: { Frame } } } = {}
	local ripples: { { frame: Frame, x: number, y: number, phase: number } } = {}
	local meta = SceneArt.meta :: any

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
			copy = image(planes, layer.sprite, math.round(layer.entry.z * 10))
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
		leaves[i] = effect("Leaf", if i % 3 == 0 then "#A9E07A" elseif i % 3 == 1 then "#4BA54C" else "#74C25A", 92)
	end
	local birds: { { body: Effect, wings: { Frame } } } = {}
	for i = 1, 5 do
		local body = effect("Bird", "#2E3048", 93)
		local wings = {}
		for side = -1, 1, 2 do
			table.insert(
				wings,
				Screen.frame(body.frame, {
					Name = "Wing",
					BackgroundTransparency = 0,
					BackgroundColor3 = body.frame.BackgroundColor3,
					AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 1),
					Position = UDim2.fromScale(if side < 0 then 0 else 1, 0.5),
					ZIndex = 93,
				})
			)
		end
		birds[i] = { body = body, wings = wings }
	end
	local twinkles: { Effect } = {}
	for i = 1, 16 do
		twinkles[i] = effect("Twinkle", if i % 4 == 0 then "#FFE9B0" elseif i % 4 == 1 then "#CFE9FF" else "#FFFFFF", 6)
	end
	local meteor = effect("ShootingStar", "#F2FAFF", 7, NumberSequence.new(1, 0))
	meteor.frame.Rotation = 22
	-- Tiny high-altitude jets over the sunset cloud sea, each trailing a thin contrail that fades out.
	local CONTRAIL = 10
	local jets: { { body: Effect, tail: Effect, wing: Effect, trail: { Effect } } } = {}
	for i = 1, 2 do
		local trail = {}
		for j = 1, CONTRAIL do
			trail[j] = effect("Contrail", "#FFF4EC", 4)
		end
		jets[i] = {
			body = effect("Jet", "#F4F5FA", 5),
			tail = effect("JetTail", "#C9CCE0", 5),
			wing = effect("JetWing", "#7E84A8", 5),
			trail = trail,
		}
	end

	-- Deterministic per-effect seeds.
	local function seed(i: number, salt: number): number
		local h = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
		return h - math.floor(h)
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
		-- Small birds glide across the valley sky (250 - 900 m), two of them the other way.
		-- They glide off into the cloud deck as it closes over the vale (~800 m).
		local valley = smooth((c - 470) / 60) * (1 - smooth((c - 770) / 40))
		for i, bird in birds do
			local speed = 0.014 + i * 0.003
			local bx = (seed(i, 5) + t * (if i % 2 == 0 then -speed else speed)) % 1.2 - 0.1
			local y = height * (0.1 + (i % 3) * 0.07 + seed(i, 9) * 0.05) + math.sin(t * 0.8 + i) * 4 * k
			place(bird.body, width * bx, y, if valley > 0 then valley else 0, 2 * k, k)
			if bird.body.frame.Visible then
				local flap = math.floor(t * 6 + i) % 2
				local size = UDim2.fromOffset(2 * k, if flap == 0 then k else 2 * k)
				for _, wing in bird.wings do
					if wing.Size ~= size then
						wing.Size = size
					end
					wing.BackgroundTransparency = bird.body.frame.BackgroundTransparency
				end
			end
		end
		-- Small jets crossing high over the sunset cloud sea (1,100 - 8,000 m), one each way.
		local jetZone = smooth((c - 880) / 40) * (1 - smooth((c - 1640) / 100))
		for i, jet in jets do
			local dir = if i == 1 then 1 else -1
			local cycle = 26 + i * 9
			local u = ((t + seed(i, 11) * cycle) % cycle) / cycle -- 0..1 across, then off screen
			local span = width + 90 * k
			local x = if dir > 0 then -45 * k + u * span else width + 45 * k - u * span
			local y = height * (0.1 + i * 0.07) + math.round(math.sin(t * 0.13 + i) * 2) * k
			local alpha = if jetZone > 0 then jetZone else 0
			place(jet.body, x, y, alpha, 7 * k, k)
			place(jet.tail, x - dir * 3 * k, y - k, alpha, k, k)
			place(jet.wing, x, y + k, alpha, 2 * k, k)
			for j, puff in jet.trail do
				local fade = 1 - j / (CONTRAIL + 1)
				place(puff, x - dir * (1 + j * 5) * k, y, alpha * fade * 0.7, 5 * k, k)
			end
		end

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
				puff.Position = UDim2.new(stackX, -(beat * 9 + math.sin(beat * 5 + i)) * k, stackY, -(1 + beat * 6) * k)
				puff.Size = UDim2.fromOffset(s, s)
				puff.BackgroundTransparency = 0.15 + beat * 0.85
			end
		end
		for _, ripple in ripples do
			local u = (t * 0.35 + ripple.phase) % 1
			ripple.frame.Position = UDim2.fromScale(ripple.x, ripple.y)
			ripple.frame.Size = UDim2.fromOffset(math.round((2 + u * 10) * k), k)
			ripple.frame.BackgroundTransparency = 0.3 + u * 0.7
		end
	end

	local function updateLayer(layer: Layer, width: number, height: number, anchor: number, c: number, t: number)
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
				+ (e.sink + math.max(0, e.rise - c) * e.riseRate + math.max(0, c - e.drift) * e.driftRate) * k
		elseif entry.special == "sky" then
			bottom = height * (entry.y or 0) + h + math.max(0, SceneArt.SKY_RISE - c) * entry.f * k
		elseif entry.special == "stars" then
			bottom = 0
		else
			bottom = anchor + (c * entry.f - entry.o) * k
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

	local function update(pixels: number, viewportHeight: number, time: number, reduced: boolean, center: number?)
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
			sunset.Visible = glow > 0
		end
		for _, layer in layers do
			updateLayer(layer, width, height, anchor, c, motionTime)
		end
		updateEffects(width, height, anchor, c, motionTime)
		upper.update(width, height, c, motionTime, k)
	end

	return {
		root = root,
		update = update,
		-- The camera height in art pixels the scenery last drew (tests and debugging).
		height = function(): number
			return currentC
		end,
	}
end

return Scenery
