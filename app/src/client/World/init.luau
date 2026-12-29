--!strict

local GuiService = game:GetService("GuiService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local AirRush = require(script.AirRush)
local SpeedStrikes = require(script.SpeedStrikes)
local CloudStream = require(script.CloudStream)
local Planes = require(script.Planes)
local Art = require(script.Art)
local Bands = require(script.Bands)
local Weather = require(script.Weather)
local WorldAnimator = require(script.WorldAnimator)
local Scenery = require(script.Scenery)
local Gates = require(script.Gates)

local FLOOR_PADDING = 920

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

-- Launch ring: the moment a climb launches, a quick wind-ring pulse expands and fades out under the pet within
-- RING_SECONDS, so nothing is left standing beside it. A flat ellipse (RING_FLAT) whose near arc is brighter,
-- widening from RING_FROM to RING_TO px and sinking RING_SINK px as the pet lifts away. Never under Reduce Motion.
local RING_SECONDS = 0.35
local RING_FROM, RING_TO, RING_FLAT, RING_SINK = 40, 150, 0.3, 16
-- The ring starts centred on the pet's paws, RING_FEET px below the camera centre (the pet's centre) at mascot
-- display scale 1; layout passes the display scale, which shrinks the pet on short screens.
local RING_FEET = 34
-- { colour, delay (s), size scale }: a white outer ring and a slightly later, smaller cyan echo.
local RINGS = {
	{ Color3.fromHex("#FFFFFF"), 0, 1 },
	{ Color3.fromHex("#9FEFFF"), 0.05, 0.72 },
}
local RING_END = RING_SECONDS + RINGS[#RINGS][2]

local World = {}
World.altitudeToPixels = Bands.altitudeToPixels
World.restPixels = Bands.restPixels
World.bed = Bands.bed
World.climbDuration = climbDuration
World.glide = glide

function World.create(parent: Instance, render: (number, number, number, number, number) -> ())
	local world = Screen.frame(parent, {
		Name = "World",
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("#16192E"),
	})
	local scenery = Scenery.create(world)
	local camera = Screen.frame(world, { Size = UDim2.fromScale(1, 1) })
	local track = Screen.frame(
		camera,
		{ Name = "WorldTrack", Size = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(0, 1) }
	)
	-- The upper sky's airliners fly in Scenery's Airliners layer (between the cloud sea and the cliffs).
	local planes = Planes.create(scenery.airliners)
	local weatherLayer = Screen.frame(world, { Name = "Weather", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local weather = Weather.create(weatherLayer)
	-- Layer order: scenery (1) < weather and any sky takeover (2) < Jet Stream+ cloud stream (3)
	-- < speed lines (4) < question dim (5) < band banner (6). The mascot and HUD live above the World.
	local clouds = CloudStream.create(world, 3)
	local rushLayer = Screen.frame(world, { Name = "AirRush", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local rush = AirRush.create(rushLayer)
	local strikes = SpeedStrikes.create(rushLayer)
	local rings: { { frame: Frame, stroke: UIStroke, delay: number, scale: number } } = {}
	for _, spec in RINGS do
		local ring = Screen.frame(world, {
			Name = "LaunchRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Interactable = false,
			Visible = false,
			ZIndex = 4,
		})
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Color = spec[1]
		stroke.Thickness = 3
		stroke.Parent = ring
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Transparency = NumberSequence.new(0.55, 0)
		gradient.Parent = stroke
		table.insert(rings, { frame = ring, stroke = stroke, delay = spec[2], scale = spec[3] })
	end
	-- Seconds since the last launch ring fired (RING_END = idle), and whether the current climb still owes one.
	local ringAge, launchPending = RING_END, false
	local feet = RING_FEET
	local skyCovered = false
	-- Noillirk Prime's cloud climb: no launch ring and no cloud stream, so only the clouds it uses are in the sky.
	local hushed = false
	-- The place name's sign: wanted by the layout, and put away while the shop covers the scenery.
	local bannerWanted, bannerAside = false, false
	-- Set when an answer settles below AirRush.QUIET_BELOW: no cloud stream or puffs, a small strike burst.
	local quietRush = false
	local currentAltitude = Instance.new("NumberValue")
	currentAltitude.Name = "CurrentAltitude"
	currentAltitude.Parent = world
	local backdrop = Screen.frame(world, {
		Name = "QuestionDim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#1A2236"),
		Interactable = false,
		Visible = false,
		ZIndex = 5,
	})
	local dimFrom, dimTo, dimElapsed = 1, 1, 0
	local function updateDim(dt: number)
		local duration = if dimTo < 1 then 0.25 else 0.12
		if dimElapsed >= duration then
			return
		end
		dimElapsed = if Screen.reduceMotion then duration else math.min(dimElapsed + dt, duration)
		local remaining = 1 - dimElapsed / duration
		backdrop.BackgroundTransparency = dimTo + (dimFrom - dimTo) * remaining ^ 3
		backdrop.Visible = backdrop.BackgroundTransparency < 1
	end
	local banner = Screen.panel(world, {
		Name = "Band",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(138, 25),
		ZIndex = 6,
		SkinOptions = { deco = 3, seed = 4 },
	}, Theme.GoldEdge)
	local bandLabel = Screen.label(
		banner,
		Bands.list[1].name,
		{ Size = UDim2.fromScale(1, 1), MaxTextSize = 14, TextColor3 = Theme.Gold }
	)
	if Screen.skin then
		-- The location's name on its own small sign, in its accent colour.
		bandLabel.Font = Theme.Title
		bandLabel.Position, bandLabel.Size = UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0)
		Screen.tint(bandLabel)
	end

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
	-- Zone callout: the new biome's name fades in top-left (below the Roblox top bar and the HUD row)
	-- for ~2 s whenever a live ascent crosses into it.
	local callout = Screen.label(world, "", {
		Name = "ZoneCallout",
		AnchorPoint = Vector2.new(0, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		TextScaled = false,
		TextSize = 22,
		Font = Theme.Title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = Color3.fromHex("#16192E"),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Visible = false,
		ZIndex = 6,
	})
	local CALLOUT_IN, CALLOUT_HOLD, CALLOUT_OUT = 0.35, 1.7, 0.6
	local calloutTime = math.huge
	-- With the framed HUD the location sign already names the place, so the callout stays off.
	local named = Screen.skin ~= nil
	-- Bottom of the HUD's top row while it shows.
	local headroom: number? = nil
	local gates = Gates.create(track, FLOOR_PADDING)

	-- Ascent state: one delta-time glide per climb in track-pixel space (so the scroll speed is exactly
	-- the glide profile at every altitude), advanced inside the single RenderStepped loop.
	local target = 0
	local fromPixels, toPixels, climbElapsed, climbTime = 0, 0, 0, 0
	-- The camera glides between resting views (Bands.restPixels: never inside the cloud ribbon), while the
	-- altitude readout counts the true metres from the climb's origin to its target over the same glide.
	local climbOrigin, trueFromPixels, trueToPixels = 0, 0, 0
	local function readout(pixels: number, eased: number): number
		local span = toPixels - fromPixels
		if math.abs(span) < 1e-6 then
			return climbOrigin + (target - climbOrigin) * eased
		end
		return Bands.pixelsToAltitude(
			trueFromPixels + (pixels - fromPixels) / span * (trueToPixels - trueFromPixels)
		)
	end
	local climbing = false
	-- The opening drop (Arrival) holds the camera at these track pixels; nil hands it back to the altitude.
	local dropPixels: number? = nil
	local gateCrossing = false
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
	local shake = 0
	local shimmer = 0
	-- Noillirk Prime climbs without a sound.
	local mute = false
	local streaksDue = false
	local wind: string? = nil
	local zoneAt = -math.huge
	local animation = WorldAnimator.connect(function(dt, time)
		local reduced = Screen.reduceMotion
		updateDim(dt)
		local envelope = 0
		local pixels
		if dropPixels then
			pixels = dropPixels
			currentAltitude.Value = Bands.pixelsToAltitude(pixels)
		elseif climbing then
			climbElapsed = if ascentAt then workspace:GetServerTimeNow() - ascentAt else climbElapsed + dt
			-- Negative elapsed = beat 1 (mascot gliding to center): the world holds perfectly still.
			local u = math.clamp(climbElapsed / math.max(climbTime, 0.001), 0, 1)
			local rising = toPixels >= fromPixels
			local eased = if rising then glide(u) else u * u * (3 - 2 * u)
			pixels = fromPixels + (toPixels - fromPixels) * eased
			currentAltitude.Value = readout(pixels, eased)
			if rising and climbElapsed > 0 then
				envelope = if u < 0.06 then u / 0.06 elseif u > 0.82 then (1 - u) / 0.18 else 1
			end
			if u >= 1 then
				climbing = false
				if rising and gateCrossing and not mute then
					Sounds.play("settle_stop")
				end
				currentAltitude.Value = target
				pixels = Bands.restPixels(target)
			end
		end
		intensity += (envelope - intensity) * (1 - math.exp(-dt * 10))
		local altitude = currentAltitude.Value
		pixels = pixels or Bands.restPixels(altitude)
		track.Position = UDim2.fromOffset(0, FLOOR_PADDING + pixels)
		local index = Bands.index(altitude)
		local summit = altitude >= Config.MaxAltitude
		if summit ~= atSummit or index ~= bandIndex then
			bandIndex = index
			local place = if summit then "Moon Gate" else Bands.list[index].name
			bandLabel.Text = if Screen.skin then string.upper(place) else place
			if climbing and gateCrossing and altitude > previous and not summit and not mute then
				if os.clock() - zoneAt > 1.2 then
					zoneAt = os.clock()
					Sounds.play("new_zone_banner")
				end
			end
			if climbing and gateCrossing and altitude > previous and not named then
				callout.Text = string.upper(bandLabel.Text)
				local inset = GuiService:GetGuiInset()
				callout.Position = UDim2.fromOffset(math.max(inset.X, 12) + 4, inset.Y + 56)
				calloutTime = 0
			end
			atSummit = summit
			if summit and previous < Config.MaxAltitude and gateCrossing and not reduced then
				Sounds.play("moon_gate")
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
		if calloutTime < CALLOUT_IN + CALLOUT_HOLD + CALLOUT_OUT then
			calloutTime += dt
			local alpha = if reduced
				then (if calloutTime < CALLOUT_IN + CALLOUT_HOLD + CALLOUT_OUT then 1 else 0)
				else math.min(
					calloutTime / CALLOUT_IN,
					(CALLOUT_IN + CALLOUT_HOLD + CALLOUT_OUT - calloutTime) / CALLOUT_OUT,
					1
				)
			alpha = math.clamp(alpha, 0, 1)
			callout.Visible = alpha > 0
			callout.TextTransparency = 1 - alpha
			callout.TextStrokeTransparency = 1 - alpha * 0.6
		end
		center += (centerTarget - center) * (if reduced then 1 else 1 - math.exp(-dt * 9))
		-- The ring fires on the first frame the climb moves (after beat 1's glide to centre), once per climb.
		if launchPending and climbing and climbElapsed > 0 then
			launchPending = false
			ringAge = if reduced or hushed then RING_END else 0
			if not (reduced or hushed or mute) then
				Sounds.play("launch_ring")
				if level == 3 then
					Sounds.play("bonus_rush")
				end
				streaksDue = level >= 2
			end
		end
		if streaksDue and (not climbing or climbElapsed > 0.25) then
			streaksDue = false
			if climbing and rushLayer.Visible then
				Sounds.play("speed_strike")
			end
		end
		if ringAge < RING_END or reduced then
			ringAge = if reduced then RING_END else ringAge + dt
			local grow = 0.85 + 0.06 * math.clamp(level, 1, 5)
			for _, ring in rings do
				local p = (ringAge - ring.delay) / RING_SECONDS
				local on = p >= 0 and p < 1
				if ring.frame.Visible ~= on then
					ring.frame.Visible = on
				end
				if on then
					local eased = 1 - (1 - p) ^ 3
					local width = (RING_FROM + (RING_TO - RING_FROM) * eased) * ring.scale * grow
					ring.frame.Size = UDim2.fromOffset(width, width * RING_FLAT)
					ring.frame.Position = UDim2.new(0.5, 0, 0, center + feet + eased * RING_SINK)
					ring.stroke.Thickness = 3 - 1.5 * eased
					ring.stroke.Transparency = p ^ 1.6
				end
			end
		end
		-- The mascot's climb pose follows the tier's rush, not metres per second (which grow with height).
		local climb = if altitude < previous - 0.01
			then (altitude - previous) / math.max(dt, 0.001)
			else intensity * (CLIMB_FOR_LEVEL[level] or 0)
		previous = altitude
		weatherLayer.Visible = not reduced
		rushLayer.Visible = not reduced and not skyCovered and intensity > 0.01 and level > 0
		if not reduced then
			weather(altitude, dt, time)
		end
		if not reduced and not skyCovered then
			rush(dt, time, level, intensity, center, quietRush)
		end
		strikes.update(dt, if rushLayer.Visible then math.min(intensity, envelope) else 0)
		local gust = if reduced or mute or level <= 0 then 0 else math.min(intensity, envelope)
		local blowing = if gust <= 0.01
			then nil
			elseif level >= 5 then "wind_lvl_5"
			elseif level >= 3 then "wind_lvl_3_4"
			else "wind_lvl_1_2"
		if wind and wind ~= blowing then
			Sounds.loop(wind, 0, 0.25)
		end
		wind = blowing
		if blowing then
			Sounds.loop(blowing, gust, 0.15)
		end
		-- Unlike the speed lines, the cloud stream also plays over a sky takeover. It follows the raw
		-- envelope (not the smoothed intensity) at the tail, so every cloud has faded out exactly when the
		-- ascent ends and none is left standing.
		clouds(
			dt,
			if reduced or quietRush or hushed then 0 else level,
			math.min(intensity, envelope),
			altitude
		)
		planes(dt, altitude, pixels, center, reduced)
		-- The opening drop is scenery only: no milestone lines or metre tags.
		if not dropPixels then
			gates.update(pixels, center, halfHeight * 2, time, reduced, gateCrossing, headroom)
		end
		scenery.update(pixels, halfHeight * 2, time, reduced, center)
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
		gateCrossing = false
		launchPending = false
		currentAltitude.Value = target
		gates.seek(Bands.restPixels(target))
		intensity = 0
		strikes.update(0, 0)
	end

	return {
		layer = world,
		currentAltitude = currentAltitude,
		gateLabels = gates.setLabels,
		placeName = function(shown: boolean)
			bannerAside = not shown
			banner.Visible = bannerWanted and not bannerAside
		end,
		dim = function(on: boolean)
			-- A 35% slate tint under the card, mascot, biome pill and HUD; lifted the moment an answer is sent.
			local targetTransparency = if on then 0.65 else 1
			if targetTransparency ~= dimTo then
				dimFrom, dimTo, dimElapsed = backdrop.BackgroundTransparency, targetTransparency, 0
				updateDim(0)
			end
		end,
		drop = function(pixels: number?)
			if dropPixels and not pixels then
				currentAltitude.Value = target
				previous = target
			end
			dropPixels = pixels
		end,
		reset = function()
			target, ascentAt = 0, nil
			settle()
			previous = 0
			track.Position = UDim2.fromOffset(0, FLOOR_PADDING)
			gates.reset()
			burstTime = math.huge
			for _, spark in sparks do
				spark.Visible = false
			end
			calloutTime = math.huge
			callout.Visible = false
			dimFrom, dimTo, dimElapsed = 1, 1, 0
			backdrop.BackgroundTransparency = 1
			backdrop.Visible = false
		end,
		-- Presentation only: the server already owns the altitude; this just glides the camera to it.
		-- `seconds` and `tierLevel` (1 Grounded-Kite .. 4 Sky High, 5 True Noillirk) come from the settled
		-- answer. The shared start time includes the glide to center; the strike tier uses the scoring ladder.
		setAltitude = function(
			value: number,
			seconds: number?,
			tierLevel: number?,
			startsAt: number?,
			fromAltitude: number?,
			tierIndex: number?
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
			fromPixels = Bands.restPixels(origin)
			toPixels = Bands.restPixels(value)
			climbOrigin, trueFromPixels, trueToPixels =
				origin, Bands.altitudeToPixels(origin), Bands.altitudeToPixels(value)
			climbElapsed = age
			if startsAt and gain > 0 then
				local u = math.clamp(age / climbTime, 0, 1)
				local livePixels = fromPixels + (toPixels - fromPixels) * glide(u)
				currentAltitude.Value = readout(livePixels, glide(u))
				gates.seek(livePixels)
				previous = currentAltitude.Value
				intensity = math.max(0, math.min(u / 0.06, (1 - u) / 0.18, 1))
			elseif fromAltitude then
				gates.seek(fromPixels)
			end
			level = if gain > 0 then (tierLevel or rushLevel(toPixels - fromPixels)) else 0
			quietRush = origin < AirRush.QUIET_BELOW
			strikes.start(if gain > 0 then tierIndex else nil, quietRush)
			-- An untimed phase snapshot can reposition the camera when joining or resuming a round.
			gateCrossing = gain > 0 and (startsAt ~= nil or seconds ~= 0)
			-- Only a live launch rings: not a climb joined part-way through, nor an untimed snapshot.
			launchPending = gateCrossing and age <= 0.1
			climbing = true
		end,
		cancelAscent = function()
			target, ascentAt = currentAltitude.Value, nil
			climbing, intensity, level = false, 0, 0
			gateCrossing = false
			launchPending = false
			gates.seek(Bands.restPixels(target))
			rushLayer.Visible = false
			strikes.update(0, 0)
		end,
		applyMotionPreference = function()
			if Screen.reduceMotion then
				settle()
				updateDim(0)
			end
		end,
		shake = function()
			shake = 0.25
		end,
		shimmer = function()
			shimmer = 0.35
		end,
		layout = function(
			centerY: number,
			height: number,
			topInset: number,
			showBanner: boolean,
			petScale: number?
		)
			centerTarget, halfHeight = centerY, height / 2
			feet = RING_FEET * (petScale or 1)
			if not positioned then
				center = centerY
				positioned = true
			end
			banner.Position = UDim2.new(0.5, 0, 0, topInset)
			local cell = Screen.cell()
			if cell > 0 then
				banner.Size = if cell == 3 then UDim2.fromOffset(186, 42) else UDim2.fromOffset(148, 30)
			end
			bannerWanted = showBanner
			banner.Visible = bannerWanted and not bannerAside
			headroom = if named and showBanner then topInset else nil
		end,
		takeover = function(covered: boolean)
			skyCovered = covered
			rushLayer.Visible = not Screen.reduceMotion and not covered and intensity > 0.01 and level > 0
		end,
		-- silent: no climb sounds either.
		hush = function(on: boolean, silent: boolean?)
			hushed, mute = on, silent == true
		end,
		destroy = function()
			animation:Disconnect()
			if wind then
				Sounds.loop(wind, 0)
			end
			world:Destroy()
		end,
	}
end

return World
