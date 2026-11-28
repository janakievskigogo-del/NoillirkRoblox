--!strict

local TweenService = game:GetService("TweenService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Space = require(script.Space)
local Screen = require(script.Parent.Screen)
local Art = require(script.Art)
local Bands = require(script.Bands)
local Weather = require(script.Weather)
local WorldAnimator = require(script.WorldAnimator)

local FLOOR_PADDING = 920
local STAR_TILE = 440
local STAR_TILES = 8
local STAR_START = Bands.altitudeToPixels(19000)

-- climbDuration: total ascent time in seconds based on metres gained.
-- Low (<48m): 1.8s steady Quad InOut
-- Mid (48m–191m): 2.5s smooth Quad InOut
-- High (192m+ = Jet Stream / Sky High): 4.0s Quart InOut (slow-start -> surge -> soft-stop)
local function climbDuration(gain: number): number
	if gain <= 0 then
		return if gain < 0 then math.clamp(1.4 + -gain / 600, 1.4, 2.2) else 0
	elseif gain >= 192 then
		return 4.0 -- Jet Stream / Sky High: full suspense curve
	elseif gain >= 48 then
		return 2.5 -- Cloud Nine / Kite: smooth mid
	else
		return 1.8 -- Grounded / Treetop: brisk but readable
	end
end

local function climbTween(gain: number): TweenInfo
	local duration = climbDuration(gain)
	if gain < 0 then
		return TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	elseif gain >= 192 then
		-- Slow-start -> surge -> soft-stop: Quart InOut gives natural suspense
		return TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
	else
		return TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	end
end

local World = {}
World.altitudeToPixels = Bands.altitudeToPixels
World.climbDuration = climbDuration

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
	local weatherLayer = Screen.frame(world, { Name = "Weather", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local weather = Weather.create(weatherLayer)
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
	local sections: { { frame: Frame, top: number, height: number, motion: { Art.Motion } } } = {}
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
		if band.name ~= "Starwake" then
			local art = Screen.frame(
				section,
				{ Size = UDim2.new(1, 0, if i == 1 then 0 else 1, if i == 1 then 375 else 0) }
			)
			sections[i] = {
				frame = section,
				top = finish,
				height = height,
				motion = if band.first >= 20000 then Space.populate(art, band.name) else Art.populate(art, i),
			}
		end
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

	local tween: Tween? = nil
	local target = 0
	local gain = 0
	local atSummit = false
	local previous = 0
	local bandIndex = 1
	local center = 320
	local centerTarget = 320
	local positioned = false
	local halfHeight = 450
	local lastTile = -1
	local shake = 0
	local animation = WorldAnimator.connect(function(dt, time)
		local reduced = Screen.reduceMotion
		local motionTime = if reduced then 0 else time
		local altitude = currentAltitude.Value
		local pixels = Bands.altitudeToPixels(altitude)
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
		local climb = (altitude - previous) / math.max(dt, 0.001)
		previous = altitude
		local lineStrength = if gain > 0 and target > altitude
			then math.clamp(0.28 + climb / 130, 0.28, 1) * math.clamp(
				(target - altitude) / math.max(gain, 1) * 2.5,
				0,
				1
			)
			else 0
		weatherLayer.Visible = not reduced
		local flash = if reduced then 0 else weather(altitude, lineStrength, dt, time)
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
		camera.Position =
			UDim2.fromOffset(math.sin(time * 105) * shake * 32, center + math.sin(time * 133) * shake * 21)
		render(altitude, climb, dt, time, center)
	end)

	return {
		currentAltitude = currentAltitude,
		setAltitude = function(value: number)
			if value == target then
				return
			end
			target = value
			if tween then
				tween:Cancel()
				tween = nil
			end
			if Screen.reduceMotion then
				currentAltitude.Value = value
				return
			end
			gain = value - currentAltitude.Value
			local nextTween = TweenService:Create(currentAltitude, climbTween(gain), { Value = value })
			tween = nextTween
			nextTween:Play()
		end,
		applyMotionPreference = function()
			if Screen.reduceMotion then
				if tween then
					tween:Cancel()
					tween = nil
				end
				currentAltitude.Value = target
				gain = 0
			end
		end,
		shake = function()
			shake = 0.25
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
		destroy = function()
			animation:Disconnect()
			if tween then
				tween:Cancel()
			end
			world:Destroy()
		end,
	}
end

return World
