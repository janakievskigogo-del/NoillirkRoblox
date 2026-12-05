--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Space = require(script.Space)
local Screen = require(script.Parent.Screen)
local AirRush = require(script.AirRush)
local Planes = require(script.Planes)
local Art = require(script.Art)
local Bands = require(script.Bands)
local Weather = require(script.Weather)
local WorldAnimator = require(script.WorldAnimator)

local FLOOR_PADDING = 920
local STAR_TILE = 440
local STAR_TILES = 8
local STAR_START = Bands.altitudeToPixels(19000)
-- Tall cloud bands are drawn in slices of about this many pixels, each with its own cloud scatter.
local SKY_SLICE = 1000

-- Fallback ascent length when the server did not send ascentSeconds (it always does for answers).
local function climbDuration(gain: number): number
	if gain <= 0 then
		return if gain < 0 then math.clamp(1.4 + -gain / 600, 1.4, 2.2) else 0
	end
	return 2.5
end

-- Continuous glide: a brief soft lift-off, one long steady cruise, then a soft feather-settle at the
-- stop. Velocity is continuous everywhere (no slow -> surge -> slow EaseInOut), so the climb reads
-- as one fluid upward flow on every tier.
local LIFT_OFF, SETTLE = 0.08, 0.22
local AREA = LIFT_OFF / 2 + (1 - LIFT_OFF - SETTLE) + SETTLE / 2
local function glide(u: number): number
	if u <= 0 then
		return 0
	elseif u >= 1 then
		return 1
	end
	local distance
	if u < LIFT_OFF then
		local s = u / LIFT_OFF
		distance = LIFT_OFF * (s ^ 3 - s ^ 4 / 2)
	elseif u < 1 - SETTLE then
		distance = LIFT_OFF / 2 + (u - LIFT_OFF)
	else
		local s = (u - (1 - SETTLE)) / SETTLE
		distance = LIFT_OFF / 2
			+ (1 - LIFT_OFF - SETTLE)
			+ SETTLE * (s / 2 + math.sin(math.pi * s) / (2 * math.pi))
	end
	return distance / AREA
end

-- Air-rush level from the pixels scrolled when no tier was given (other climbers' updates).
local function rushLevel(pixels: number): number
	return if pixels >= 660
		then 4
		elseif pixels >= 400 then 3
		elseif pixels >= 200 then 2
		elseif pixels > 0 then 1
		else 0
end
-- Climb strength reported to the mascot per air-rush level, so its climb pose follows the tier.
local CLIMB_FOR_LEVEL = { 20, 45, 80, 150, 170 }

local World = {}
World.altitudeToPixels = Bands.altitudeToPixels
World.climbDuration = climbDuration
World.glide = glide

type Section = { frame: Frame, top: number, height: number, motion: { Art.Motion } }

function World.create(parent: Instance, render: (number, number, number, number, number) -> ())
	local world = Screen.frame(parent, {
		Name = "World",
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("#16192E"),
	})
	local camera = Screen.frame(world, { Size = UDim2.fromScale(1, 1) })
	local track = Screen.frame(camera, { Name = "WorldTrack", AnchorPoint = Vector2.new(0, 1) })
	local planeLayer = Screen.frame(camera, { Name = "Planes", Size = UDim2.fromScale(1, 1) })
	local planes = Planes.create(planeLayer)
	local weatherLayer = Screen.frame(world, { Name = "Weather", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local weather = Weather.create(weatherLayer)
	local rushLayer = Screen.frame(world, { Name = "AirRush", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local rush = AirRush.create(rushLayer)
	local skyCovered = false
	local currentAltitude = Instance.new("NumberValue")
	currentAltitude.Name = "CurrentAltitude"
	currentAltitude.Parent = world
	local banner = Screen.panel(
		world,
		{ Name = "Band", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(138, 25), ZIndex = 3 },
		Theme.GoldEdge
	)
	local bandLabel = Screen.label(
		banner,
		Bands.list[1].name,
		{ Size = UDim2.fromScale(1, 1), MaxTextSize = 14, TextColor3 = Theme.Gold }
	)

	-- Burst from both ends of the summit banner, once per arrival.
	local sparks: { Frame } = {}
	for i = 1, 32 do
		local spark = Art.box(
			banner,
			0,
			0,
			3 + i % 3,
			4,
			if i % 3 == 0 then Theme.Mint elseif i % 3 == 1 then Theme.Gold else Theme.Coral
		)
		spark.Visible = false
		sparks[i] = spark
	end
	local burstTime = math.huge
	local sections: { Section } = {}
	for i, band in Bands.list do
		local start = Bands.altitudeToPixels(band.first)
		local nextBand = Bands.list[i + 1]
		local finish = if nextBand
			then Bands.altitudeToPixels(nextBand.first)
			else Bands.altitudeToPixels(Config.MaxAltitude)
		local overlap = if i == 1 then FLOOR_PADDING else 95
		local height = finish - start + overlap
		local section = Screen.frame(track, {
			Name = band.name,
			AnchorPoint = Vector2.new(0, 1),
			Size = UDim2.new(1, 0, 0, height),
			Position = UDim2.new(0, 0, 1, -FLOOR_PADDING - start + overlap),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
		})
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(Color3.fromHex(band.top), Color3.fromHex(band.bottom))
		if i > 1 then
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1 - overlap / height, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		gradient.Parent = section
		if band.name == "Starwake" then
			continue
		end
		if i >= 5 and band.first < 20000 then
			-- Cloud bands: slices from the top down, each culled on its own, so a band that spans
			-- thousands of pixels stays as full of clouds as the original layout.
			local slices = math.max(1, math.round(height / SKY_SLICE))
			local sliceHeight = height / slices
			for k = 0, slices - 1 do
				local top = finish - k * sliceHeight
				local slice = Screen.frame(track, {
					Name = `{band.name}{k}`,
					AnchorPoint = Vector2.new(0, 1),
					Size = UDim2.new(1, 0, 0, sliceHeight),
					Position = UDim2.new(0, 0, 1, -FLOOR_PADDING - top + sliceHeight),
				})
				table.insert(sections, {
					frame = slice,
					top = top,
					height = sliceHeight,
					motion = Art.populate(slice, i, top, sliceHeight, k),
				})
			end
			table.insert(sections, { frame = section, top = finish, height = height, motion = {} })
			continue
		end
		local art = Screen.frame(
			section,
			{ Size = UDim2.new(1, 0, if i == 1 then 0 else 1, if i == 1 then 375 else 0) }
		)
		table.insert(sections, {
			frame = section,
			top = finish,
			height = height,
			motion = if band.first >= 20000
				then Space.populate(art, band.name)
				else Art.populate(art, i, finish, height),
		})
	end

	local stars = {}
	local rng = Random.new(107)
	for i = 1, STAR_TILES do
		local tile = Screen.frame(track, { Name = "Stars", Size = UDim2.new(1, 0, 0, STAR_TILE) })
		local pixels = {}
		for j = 1, 34 do
			local size = if j % 11 == 0 then 4 else rng:NextInteger(1, 3)
			local star =
				Art.box(tile, 0, 0, size, size, Color3.fromHex(if j % 3 == 0 then "#F4DBAE" else "#CBD6F1"))
			star.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber())
			pixels[j] = star
		end
		stars[i] = { tile = tile, pixels = pixels }
	end

	-- Ascent state: one delta-time glide per climb in track-pixel space (so the scroll speed is exactly
	-- the glide profile at every altitude), advanced inside the single RenderStepped loop.
	local target = 0
	local fromPixels, toPixels, climbElapsed, climbTime = 0, 0, 0, 0
	local climbing = false
	local ascentAt: number? = nil
	local level = 0
	local intensity = 0
	local atSummit = false
	local previous = 0
	local bandIndex = 1
	local center = 320
	local centerTarget = 320
	local positioned = false
	local halfHeight = 450
	local lastTile = -1
	local shake = 0
	local shimmer = 0
	local animation = WorldAnimator.connect(function(dt, time)
		local reduced = Screen.reduceMotion
		local motionTime = if reduced then 0 else time
		local envelope = 0
		local pixels
		if climbing then
			climbElapsed = if ascentAt then workspace:GetServerTimeNow() - ascentAt else climbElapsed + dt
			-- Negative elapsed = beat 1 (mascot gliding to center): the world holds perfectly still.
			local u = math.clamp(climbElapsed / math.max(climbTime, 0.001), 0, 1)
			local rising = toPixels >= fromPixels
			pixels = fromPixels + (toPixels - fromPixels) * (if rising then glide(u) else u * u * (3 - 2 * u))
			currentAltitude.Value = Bands.pixelsToAltitude(pixels)
			if rising and climbElapsed > 0 then
				envelope = if u < 0.06 then u / 0.06 elseif u > 0.82 then (1 - u) / 0.18 else 1
			end
			if u >= 1 then
				climbing = false
				currentAltitude.Value = target
				pixels = Bands.altitudeToPixels(target)
			end
		end
		intensity += (envelope - intensity) * (1 - math.exp(-dt * 10))
		local altitude = currentAltitude.Value
		pixels = pixels or Bands.altitudeToPixels(altitude)
		local currentTile = math.max(0, math.floor((pixels - STAR_START) / STAR_TILE) - 3)
		if currentTile ~= lastTile then
			lastTile = currentTile
			local top = STAR_START + (currentTile + STAR_TILES) * STAR_TILE + FLOOR_PADDING
			track.Size = UDim2.new(1, 0, 0, top)

			for tileIndex = currentTile, currentTile + STAR_TILES - 1 do
				local star = stars[tileIndex % STAR_TILES + 1]
				star.tile.Position =
					UDim2.new(0, 0, 1, -FLOOR_PADDING - STAR_START - (tileIndex + 1) * STAR_TILE)
			end
		end
		track.Position = UDim2.fromOffset(0, FLOOR_PADDING + pixels)
		local index = Bands.index(altitude)
		local summit = altitude >= Config.MaxAltitude
		if summit ~= atSummit or index ~= bandIndex then
			bandIndex = index
			bandLabel.Text = if summit then "Moon Gate" else Bands.list[index].name
			atSummit = summit
			if summit and not reduced then
				burstTime = 0
			end
		end
		if reduced and burstTime ~= math.huge then
			burstTime = math.huge
			for _, spark in sparks do
				spark.Visible = false
			end
		end
		if burstTime < 2.5 then
			burstTime += dt
			for i, spark in sparks do
				local side = if i % 2 == 0 then 1 else -1
				spark.Visible = summit and burstTime < 2.5
				spark.Position = UDim2.new(
					if side == 1 then 1 else 0,
					side * burstTime * (12 + i % 7 * 9),
					0.5,
					burstTime * (30 * burstTime - 42 - i % 8 * 7)
				)
				spark.Rotation = i * 31 + burstTime * 90
				spark.BackgroundTransparency = math.min(1, burstTime / 2.5)
			end
		end
		center += (centerTarget - center) * (if reduced then 1 else 1 - math.exp(-dt * 9))
		-- The mascot's climb pose follows the tier's rush, not metres per second (which grow with height).
		local climb = if altitude < previous - 0.01
			then (altitude - previous) / math.max(dt, 0.001)
			else intensity * (CLIMB_FOR_LEVEL[level] or 0)
		previous = altitude
		weatherLayer.Visible = not reduced
		rushLayer.Visible = not reduced and not skyCovered and intensity > 0.01 and level > 0
		local flash = if reduced then 0 else weather(altitude, dt, time)
		if not reduced and not skyCovered then
			rush(dt, time, level, intensity, center)
		end
		planes(dt, altitude, pixels, center, reduced)
		for _, section in sections do
			local top = center + pixels - section.top
			-- Allow for branches, peaks and the parallax banks extending past a band.
			section.frame.Visible = top < halfHeight * 2 + 480 and top + section.height > -480
			if section.frame.Visible then
				local displacement = top + section.height / 2 - halfHeight
				for _, update in section.motion do
					update(motionTime, displacement, halfHeight * 2, flash)
				end
			end
		end
		local starFade = math.clamp((pixels - STAR_START + halfHeight) / math.max(halfHeight, 1), 0, 1)
		for i, star in stars do
			local top = center + pixels + star.tile.Position.Y.Offset + FLOOR_PADDING
			star.tile.Visible = starFade > 0 and top < halfHeight * 2 + 6 and top + STAR_TILE > -6
			if star.tile.Visible then
				for j, pixel in star.pixels do
					pixel.BackgroundTransparency = 1
						- starFade
							* (0.53 + math.sin(motionTime * (0.4 + j % 6 * 0.18) + j + i * 7) * 0.35)
				end
			end
		end
		shake = if reduced then 0 else math.max(0, shake - dt)
		shimmer = if reduced then 0 else math.max(0, shimmer - dt)
		-- Micro-shimmer stays within 3px (True Noillirk arrival); shake is the bigger balloon-pop jolt.
		local glint = shimmer / 0.35 * 3
		camera.Position = UDim2.fromOffset(
			math.sin(time * 105) * shake * 32 + math.sin(time * 90) * glint,
			center + math.sin(time * 133) * shake * 21 + math.cos(time * 77) * glint
		)
		render(altitude, climb, dt, time, center)
	end)

	local function settle()
		climbing = false
		currentAltitude.Value = target
		intensity = 0
	end

	return {
		layer = world,
		currentAltitude = currentAltitude,
		-- Presentation only: the server already owns the altitude; this just glides the camera to it.
		-- `seconds` and `tierLevel` (1 Grounded-Kite .. 4 Sky High, 5 True Noillirk) come from the settled
		-- answer. The shared start time includes the glide to center.
		setAltitude = function(
			value: number,
			seconds: number?,
			tierLevel: number?,
			startsAt: number?,
			fromAltitude: number?
		)
			if value == target and (not startsAt or startsAt == ascentAt) then
				return
			end
			target, ascentAt = value, startsAt
			local age = if startsAt then workspace:GetServerTimeNow() - startsAt else 0
			if Screen.reduceMotion or (startsAt and seconds and age >= seconds) then
				settle()
				previous = value
				return
			end
			local origin = fromAltitude or currentAltitude.Value
			local gain = value - origin
			climbTime = if seconds and seconds > 0 and gain > 0 then seconds else climbDuration(gain)
			if climbTime <= 0 then
				settle()
				return
			end
			fromPixels = Bands.altitudeToPixels(origin)
			toPixels = Bands.altitudeToPixels(value)
			climbElapsed = age
			if startsAt and gain > 0 then
				local u = math.clamp(age / climbTime, 0, 1)
				currentAltitude.Value =
					Bands.pixelsToAltitude(fromPixels + (toPixels - fromPixels) * glide(u))
				previous = currentAltitude.Value
				intensity = math.max(0, math.min(u / 0.06, (1 - u) / 0.18, 1))
			end
			level = if gain > 0 then (tierLevel or rushLevel(toPixels - fromPixels)) else 0
			climbing = true
		end,
		cancelAscent = function()
			target, ascentAt = currentAltitude.Value, nil
			climbing, intensity, level = false, 0, 0
			rushLayer.Visible = false
		end,
		applyMotionPreference = function()
			if Screen.reduceMotion then
				settle()
			end
		end,
		shake = function()
			shake = 0.25
		end,
		shimmer = function()
			shimmer = 0.35
		end,
		layout = function(centerY: number, height: number, topInset: number, showBanner: boolean)
			centerTarget, halfHeight = centerY, height / 2
			if not positioned then
				center = centerY
				positioned = true
			end
			banner.Position = UDim2.new(0.5, 0, 0, topInset)
			banner.Visible = showBanner
		end,
		takeover = function(covered: boolean)
			skyCovered = covered
			rushLayer.Visible = not Screen.reduceMotion and not covered and intensity > 0.01 and level > 0
		end,
		destroy = function()
			animation:Disconnect()
			world:Destroy()
		end,
	}
end

return World
