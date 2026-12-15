--!strict
-- The same animated altitude drives the world, ruler ticks and local readout. The ruler is laid out
-- on the shared AltitudeCurve (a fixed number of pixels per effective point), so every answer scrolls
-- it by its tier's share whether the climb starts at 0 m, in the village, or past 20,000 m.
--
-- The ruler floats on the open sky: there is no panel behind it or its header. Every mark is ivory or gold
-- wrapped in a midnight-navy (#0F172A) outline, so it stays sharp over bright cloud, golden sunset, snow,
-- storm and deep space alike. The local climber's equipped pet rides the line itself as the altitude marker
-- (there are no dots), with the gold altitude pill beside it; rival climbers ride the line as small pets.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local AltitudeCurve = require(Shared.AltitudeCurve)
local Config = require(Shared.Config)
local Landmarks = require(Shared.Landmarks)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Screen)
local PetMarkers = require(script.Parent.PetMarkers)
local RulerPlacement = require(script.Parent.RulerPlacement)
local Ui = require(script.Parent.Ui)

local NAVY = Color3.fromHex("#0F172A")
local IVORY = Color3.fromHex("#FFFDF7")
local GOLD = Color3.fromHex("#FACC15")
local TEXT_STROKE = 2
-- The local pet is drawn at PetMarkers.scale GUI px per art pixel (32 px box); rivals ride the line at 1x.
local PET_SCALE = PetMarkers.scale
local PET_SIZE = PetMarkers.size * PET_SCALE
local RIVAL_LANES = { 0, -6, 6 }
local READOUT_MIN, READOUT_MAX = 8, 13
local TICK_HEIGHT = 14
-- Outlined labels closer than this (centre to centre) would touch, so one of them steps aside.
local LABEL_SPACING = 17
local PIXELS_PER_POINT = 2
local TICK_POINTS = 14 -- about one labelled tick per 28 px of ruler
local NICE = { 1, 2, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }
-- While the question card is open the ruler fades by the same 35% as the world's tint behind the card.
local DIM = 0.35
-- Layers (ZIndexBehavior.Sibling): navy backings sit under the spine, whose outline sits under every fill,
-- so ticks and rungs join the line seamlessly.
local Z_BACKING, Z_SPINE, Z_TICK, Z_MARK, Z_RIVAL, Z_PILL, Z_PET, Z_HEADER = 1, 2, 3, 4, 5, 6, 7, 8

-- Fixed tick values, evenly spread along the curve and rounded to a step that suits each height, with an
-- unlabelled minor tick halfway between each pair.
local TICKS: { { meters: number, points: number } } = {}
local MINORS: { number } = {}
do
	local last = -1
	local topPoints = AltitudeCurve.points(Config.MaxAltitude)
	for p = 0, topPoints + TICK_POINTS, TICK_POINTS do
		local meters = AltitudeCurve.altitude(p)
		local span = AltitudeCurve.altitude(p + TICK_POINTS) - meters
		local step = NICE[#NICE]
		for _, nice in NICE do
			if nice >= span * 0.75 then
				step = nice
				break
			end
		end
		local rounded = math.min(Config.MaxAltitude, math.floor(meters / step + 0.5) * step)
		if rounded > last then
			last = rounded
			table.insert(TICKS, { meters = rounded, points = AltitudeCurve.points(rounded) })
		end
	end
	for i = 1, #TICKS - 1 do
		table.insert(MINORS, (TICKS[i].points + TICKS[i + 1].points) / 2)
	end
end

type PixelPet = { box: Frame, show: (id: string) -> () }
type Marker = {
	pet: PixelPet,
	value: NumberValue,
	target: number,
	lane: number,
	tween: Tween?,
}
type Tick = { backing: Frame, bar: Frame, label: TextLabel, meters: number }
type Minor = { backing: Frame, bar: Frame }
type Notch = { backing: Frame, bar: Frame, label: TextLabel, height: number }
type Climber = { userId: number, altitude: number, mascot: string? }
local AltitudeBar = {}

local function stop(marker: Marker)
	if marker.tween then
		marker.tween:Cancel()
		marker.tween:Destroy()
		marker.tween = nil
	end
end

function AltitudeBar.width(viewportWidth: number): number
	return if viewportWidth < 640 then 78 else 98
end

-- Whether Roblox's Captures toolbar is showing (it stays enabled so players can record clips).
local function capturesShowing(): boolean
	local ok, enabled = pcall(function()
		return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Captures)
	end)
	return ok and enabled == true
end

-- Where the ruler goes for this viewport: clear of the Captures toolbar whenever it is showing. `reserve` is
-- the width the round's prompt card keeps clear past the right inset; `extra` is any width the card also
-- keeps clear past the ruler (the side-by-side players panel).
function AltitudeBar.placement(
	viewportWidth: number,
	left: number,
	right: number,
	extra: number?
): RulerPlacement.Placement
	return RulerPlacement.place(
		viewportWidth,
		left,
		right,
		AltitudeBar.width(viewportWidth),
		capturesShowing(),
		extra
	)
end

-- relayout runs when the Captures toolbar is shown or hidden, so the whole HUD can make room again.
function AltitudeBar.create(parent: Instance, relayout: (() -> ())?)
	local G = RulerPlacement.geometry(AltitudeBar.width(math.huge), PET_SIZE)
	-- Above the round and reveal screens in the same layer (the reveal's dim shade included), like the HUD: only
	-- the ruler's own dim fades it.
	local root = Screen.frame(parent, { Name = "AltitudeRuler", AnchorPoint = Vector2.new(1, 0), ZIndex = 2 })

	-- Everything the dim fades: each entry is an instance, a transparency property and its resting value. Pooled
	-- instances register once when created, so fading never creates anything.
	local faded: { { any } } = {}
	local fade = 0
	local function track(inst: Instance, prop: string)
		local base = (inst :: any)[prop] :: number
		table.insert(faded, { inst, prop, base })
		if fade > 0 then
			(inst :: any)[prop] = base + (1 - base) * fade
		end
	end
	local function applyFade()
		for _, entry in faded do
			local base = entry[3]
			entry[1][entry[2]] = base + (1 - base) * fade
		end
	end
	local function solid(props: { [string]: any }): Frame
		local frame = Screen.frame(root, props)
		frame.BackgroundTransparency = 0
		track(frame, "BackgroundTransparency")
		return frame
	end
	local function outlined(label: TextLabel): TextLabel
		local stroke = Ui.make("UIStroke", {
			Color = NAVY,
			Thickness = TEXT_STROKE,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
			LineJoinMode = Enum.LineJoinMode.Round,
			Parent = label,
		})
		track(label, "TextTransparency")
		track(stroke, "Transparency")
		return label
	end
	local function markLabel(text: string, colour: Color3, font: Enum.Font): TextLabel
		return outlined(Screen.label(root, text, {
			Font = font,
			TextColor3 = colour,
			MaxTextSize = 13,
			Size = UDim2.new(1, -G.labelX - 3, 0, TICK_HEIGHT),
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = Z_MARK,
		}))
	end

	-- A pooled whole-pixel pet: equipping another pet recolours and repositions the same Frames (no per-frame or
	-- per-swap churn). Colour 1 is the solid navy silhouette; every other colour is painted over it.
	local function pixelPet(name: string, scale: number, z: number): PixelPet
		local box = Screen.frame(root, {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(PetMarkers.size * scale, PetMarkers.size * scale),
			ZIndex = z,
		})
		local cells: { Frame } = {}
		local shown: string? = nil
		local function show(id: string)
			if id == shown then
				return
			end
			shown = id
			local marker = PetMarkers.markers[id] or PetMarkers.markers[Config.Mascots[1].id]
			local colours: { Color3 } = {}
			for i, hex in marker.palette do
				colours[i] = Color3.fromHex(hex)
			end
			local rects = marker.rects
			local count = #rects // 5
			for i = 1, count do
				local cell = cells[i]
				if not cell then
					cell = Screen.frame(box, { Name = "Px", BackgroundTransparency = 0 })
					track(cell, "BackgroundTransparency")
					cells[i] = cell
				end
				local at = (i - 1) * 5
				local colour = rects[at + 5]
				cell.Position = UDim2.fromOffset(rects[at + 1] * scale, rects[at + 2] * scale)
				cell.Size = UDim2.fromOffset(rects[at + 3] * scale, rects[at + 4] * scale)
				cell.BackgroundColor3 = colours[colour]
				cell.ZIndex = if colour == 1 then 1 else 2
				cell.Visible = true
			end
			for i = count + 1, #cells do
				cells[i].Visible = false
			end
		end
		return { box = box, show = show }
	end

	-- The spine: a crisp ivory line in a navy outline, from under the header to the foot of the ruler.
	local spine = solid({
		Name = "Spine",
		Position = UDim2.fromOffset(G.spineX, G.spineTop),
		Size = UDim2.new(0, G.spineWidth, 1, -G.spineTop - G.spineOutline - 1),
		BackgroundColor3 = IVORY,
		ZIndex = Z_SPINE,
	})
	track(
		Ui.make("UIStroke", {
			Color = NAVY,
			Thickness = G.spineOutline,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Parent = spine,
		}),
		"Transparency"
	)

	-- The gold altitude pill, level with the pet on the line and to its right.
	local pill = solid({
		Name = "CurrentAltitude",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(G.pillX, 0),
		Size = UDim2.new(1, -G.pillX - G.pillStroke, 0, G.pillHeight),
		BackgroundColor3 = GOLD,
		ZIndex = Z_PILL,
	})
	Ui.corner(G.pillHeight // 2).Parent = pill
	track(Ui.make("UIStroke", { Color = NAVY, Thickness = G.pillStroke, Parent = pill }), "Transparency")
	local readout = Screen.label(pill, "0m", {
		TextColor3 = NAVY,
		Font = Theme.Mono,
		MaxTextSize = READOUT_MAX,
		Position = UDim2.fromOffset(1, 0),
		Size = UDim2.new(1, -2, 1, 0),
	})
	track(readout, "TextTransparency")
	-- Always one line: Roblox forces TextWrapped on with TextScaled, so the readout is unscaled and unwrapped,
	-- and fitReadout steps down from 13 to 8 px for the largest size that fits the pill ("100,000m" on a narrow
	-- phone ruler included).
	readout.TextScaled = false
	readout.TextWrapped = false
	local readoutLimits = readout:FindFirstChildWhichIsA("UITextSizeConstraint") :: UITextSizeConstraint
	readoutLimits.MinTextSize = READOUT_MIN
	local fitChars, fitWidth = -1, -1
	local function fitReadout()
		local width = readout.AbsoluteSize.X
		local chars = #readout.Text
		if chars == fitChars and width == fitWidth then
			return
		end
		fitChars, fitWidth = chars, width
		local size = readoutLimits.MinTextSize
		for candidate = readoutLimits.MaxTextSize, readoutLimits.MinTextSize, -1 do
			local bounds =
				TextService:GetTextSize(readout.Text, candidate, readout.Font, Vector2.new(1000, 100))
			if bounds.X <= width then
				size = candidate
				break
			end
		end
		readout.TextSize = size
	end

	-- The local climber's equipped pet, centred on the spine as the altitude marker.
	local pet = pixelPet("PetMarker", PET_SCALE, Z_PET)
	local petShown = Config.Mascots[1].id
	pet.show(petShown)
	local petBob = 0
	local lastAltitude: number? = nil
	-- Captures can be toggled at runtime with no signal to listen to, so the ruler checks once a second.
	local capturesSeen = capturesShowing()
	local nextCapturesCheck = 0

	-- Next-landmark header pinned to the top of the ruler: outlined text straight on the sky.
	local nextPanel =
		Screen.frame(root, { Name = "NextLandmark", Size = UDim2.new(1, 0, 0, G.header), ZIndex = Z_HEADER })
	local nextName = outlined(Screen.label(nextPanel, "", {
		Position = UDim2.fromOffset(3, 0),
		Size = UDim2.new(1, -6, 0, 15),
		Font = Theme.BodyBold,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
	}))
	local nextDistance = outlined(Screen.label(nextPanel, "", {
		Position = UDim2.fromOffset(3, 15),
		Size = UDim2.new(1, -6, 0, 14),
		Font = Theme.Mono,
		TextColor3 = IVORY,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 11,
	}))

	-- Landmark rungs: a gold bar off the spine and a gold label, never a dot.
	local notches: { Notch } = {}
	for i, landmark in Landmarks do
		local backing = solid({
			Name = "Landmark",
			Size = UDim2.fromOffset(G.rungLength + 2, 5),
			BackgroundColor3 = NAVY,
			Visible = false,
			ZIndex = Z_BACKING,
		})
		local bar = solid({
			Name = "Landmark",
			Size = UDim2.fromOffset(G.rungLength, 3),
			BackgroundColor3 = GOLD,
			Visible = false,
			ZIndex = Z_MARK,
		})
		local label = markLabel(landmark.name, GOLD, Theme.BodyBold)
		label.Name = "Landmark"
		label.Visible = false
		notches[i] = { backing = backing, bar = bar, label = label, height = landmark.height }
	end

	local ticks: { Tick } = {}
	local minors: { Minor } = {}
	local markers: { [number]: Marker } = {}
	local spare: { Marker } = {}
	local created = 0
	local localId = Players.LocalPlayer.UserId
	local pixelsPerPoint, tickCount, height, half = PIXELS_PER_POINT, 0, 0, 0
	local drawnAltitude = -1
	local fadeFrom, fadeTo, fadeElapsed = 0, 0, math.huge
	local lastClock = os.clock()

	local function addTick()
		local backing = solid({
			Name = "Tick",
			Size = UDim2.fromOffset(G.majorLength + 2, 5),
			BackgroundColor3 = NAVY,
			ZIndex = Z_BACKING,
		})
		local bar = solid({
			Name = "Tick",
			Size = UDim2.fromOffset(G.majorLength, 3),
			BackgroundColor3 = IVORY,
			ZIndex = Z_TICK,
		})
		local label = markLabel("", IVORY, Theme.BodyBold)
		label.Name = "Tick"
		table.insert(ticks, { backing = backing, bar = bar, label = label, meters = -1 })
		local minorBacking = solid({
			Name = "MinorTick",
			Size = UDim2.fromOffset(G.minorLength + 2, 3),
			BackgroundColor3 = NAVY,
			ZIndex = Z_BACKING,
		})
		local minorBar = solid({
			Name = "MinorTick",
			Size = UDim2.fromOffset(G.minorLength, 1),
			BackgroundColor3 = IVORY,
			ZIndex = Z_TICK,
		})
		table.insert(minors, { backing = minorBacking, bar = minorBar })
	end

	local function acquireMarker(altitude: number): Marker
		local cached = table.remove(spare)
		if cached then
			cached.value.Value, cached.target = altitude, altitude
			return cached
		end
		local rival = pixelPet("Climber", 1, Z_RIVAL)
		rival.box.Visible = false
		local value = Instance.new("NumberValue")
		value.Value = altitude
		value.Parent = rival.box
		local lane = created % #RIVAL_LANES + 1
		created += 1
		return { pet = rival, value = value, target = altitude, lane = lane, tween = nil }
	end

	-- Whole-pixel row on the ruler for a point on the curve, at the current altitude.
	local function rowFor(points: number, markPoints: number): number
		return math.floor(half + (points - markPoints) * pixelsPerPoint + 0.5)
	end

	local function drawMarker(marker: Marker, points: number)
		local y = rowFor(points, AltitudeCurve.points(marker.value.Value))
		local reach = PetMarkers.size // 2 + 1
		marker.pet.box.Position = UDim2.fromOffset(
			G.petCenter + RIVAL_LANES[marker.lane],
			math.clamp(y, G.spineTop + reach, math.max(G.spineTop + reach, height - reach))
		)
	end

	local function stepFade(dt: number)
		local duration = if fadeTo > 0 then 0.25 else 0.12
		if fadeElapsed >= duration then
			return
		end
		fadeElapsed = if Screen.reduceMotion then duration else math.min(fadeElapsed + dt, duration)
		local remaining = 1 - fadeElapsed / duration
		fade = fadeTo + (fadeFrom - fadeTo) * remaining ^ 3
		applyFade()
	end

	return {
		root = root,
		layout = function(
			width: number,
			right: number,
			top: number,
			availableHeight: number,
			placement: RulerPlacement.Placement?
		)
			local narrow = width < 640
			height = math.max(0, math.floor(availableHeight))
			half = height // 2
			local place = placement or AltitudeBar.placement(width, right, right)
			capturesSeen = capturesShowing()
			if place.side == "Left" then
				root.AnchorPoint = Vector2.zero
				root.Position = UDim2.fromOffset(place.offset, top)
			else
				root.AnchorPoint = Vector2.new(1, 0)
				root.Position = UDim2.new(1, -place.offset, 0, top)
			end
			root.Size = UDim2.fromOffset(AltitudeBar.width(width), height)
			pill.Position = UDim2.fromOffset(G.pillX, half)
			pet.box.Position = UDim2.fromOffset(G.petCenter, half - petBob)
			pet.box.Visible = half - PET_SIZE // 2 >= G.header
			pixelsPerPoint = if narrow then PIXELS_PER_POINT * 0.85 else PIXELS_PER_POINT
			tickCount = math.ceil(height / (TICK_POINTS * pixelsPerPoint * 0.5)) + 2
			for _ = #ticks + 1, tickCount do
				addTick()
			end
			for i = tickCount + 1, #ticks do
				local tick, minor = ticks[i], minors[i]
				tick.backing.Visible, tick.bar.Visible, tick.label.Visible = false, false, false
				minor.backing.Visible, minor.bar.Visible = false, false
			end
		end,
		-- Equipping another pet (Shop or Inventory, via the Profile push) swaps the marker at once.
		pet = function(id: string?)
			local want = id or Config.Mascots[1].id
			if want ~= petShown then
				petShown = want
				pet.show(want)
			end
		end,
		-- The question card is open: fade the ruler back by the world's 35%; lift it the moment an answer is sent.
		dim = function(on: boolean)
			local target = if on then DIM else 0
			if target == fadeTo then
				return
			end
			fadeFrom, fadeTo, fadeElapsed = fade, target, 0
			if Screen.reduceMotion then
				stepFade(0)
			end
		end,
		applyMotionPreference = function()
			if Screen.reduceMotion then
				for _, marker in markers do
					stop(marker)
					marker.value.Value = marker.target
				end
				stepFade(0)
			end
		end,
		players = function(list: { Climber })
			local keep: { [number]: boolean } = {}
			for _, player in list do
				keep[player.userId] = true
			end
			for id, marker in markers do
				if not keep[id] then
					stop(marker)
					marker.pet.box.Visible = false
					table.insert(spare, marker)
					markers[id] = nil
				end
			end
			for _, player in list do
				local userId = player.userId
				if userId == localId then
					continue
				end
				local marker = markers[userId] or acquireMarker(player.altitude)
				markers[userId] = marker
				-- Each rival rides the line as their own small pixel pet.
				marker.pet.show(player.mascot or Config.Mascots[1].id)
				if marker.target ~= player.altitude then
					stop(marker)
					marker.target = player.altitude
					if Screen.reduceMotion then
						marker.value.Value = marker.target
						continue
					end
					local duration =
						math.clamp(1.4 + math.abs(marker.target - marker.value.Value) / 600, 1.4, 2.2)
					local tween = TweenService:Create(
						marker.value,
						TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Value = marker.target }
					)
					marker.tween = tween
					tween:Play()
				end
			end
		end,
		update = function(altitude: number)
			local now = os.clock()
			stepFade(now - lastClock)
			lastClock = now
			local points = AltitudeCurve.points(altitude)
			local first, last = G.spineTop + 4, height - 6
			-- Bars stay out from under the pet; labels stay clear of the pet and the pill.
			local petReach, labelReach = PET_SIZE // 2 + 1, math.max(PET_SIZE // 2, G.pillHeight // 2 + 2) + 3
			local used = 0
			for _, mark in TICKS do
				local y = rowFor(points, mark.points)
				if y >= first and y <= last and used < tickCount then
					used += 1
					local tick = ticks[used]
					local clear = math.abs(y - half) > petReach
					tick.backing.Visible, tick.bar.Visible = clear, clear
					tick.label.Visible = math.abs(y - half) > labelReach
					tick.backing.Position = UDim2.fromOffset(G.tickX - 1, y - 2)
					tick.bar.Position = UDim2.fromOffset(G.tickX, y - 1)
					tick.label.Position = UDim2.fromOffset(G.labelX, y - TICK_HEIGHT // 2)
					if tick.meters ~= mark.meters then
						tick.meters = mark.meters
						tick.label.Text = Screen.format(mark.meters) .. "m"
					end
				end
			end
			for i = used + 1, tickCount do
				local tick = ticks[i]
				tick.backing.Visible, tick.bar.Visible, tick.label.Visible = false, false, false
			end
			local usedMinors = 0
			for _, markPoints in MINORS do
				local y = rowFor(points, markPoints)
				if y >= first and y <= last and usedMinors < tickCount then
					usedMinors += 1
					local minor = minors[usedMinors]
					local clear = math.abs(y - half) > petReach
					minor.backing.Visible, minor.bar.Visible = clear, clear
					minor.backing.Position = UDim2.fromOffset(G.tickX - 1, y - 1)
					minor.bar.Position = UDim2.fromOffset(G.tickX, y)
				end
			end
			for i = usedMinors + 1, tickCount do
				local minor = minors[i]
				minor.backing.Visible, minor.bar.Visible = false, false
			end
			-- Landmark rungs sit at their true heights (passing behind the pet); a label that would collide with
			-- the one above it is dropped (the rung stays), and tick labels beside a landmark label are hidden.
			local lastLabelY = -math.huge
			local nextLandmark: Notch? = nil
			local nextIndex = 0
			for i, notch in notches do
				local y = rowFor(points, AltitudeCurve.points(notch.height))
				local shown = y >= first and y <= last
				notch.backing.Visible, notch.bar.Visible = shown, shown
				notch.label.Visible = false
				if shown then
					notch.backing.Position = UDim2.fromOffset(G.tickX - 1, y - 2)
					notch.bar.Position = UDim2.fromOffset(G.tickX, y - 1)
					notch.label.Position = UDim2.fromOffset(G.labelX, y - TICK_HEIGHT // 2)
					notch.label.Visible = math.abs(y - lastLabelY) >= LABEL_SPACING
						and math.abs(y - half) > labelReach
					if notch.label.Visible then
						lastLabelY = y
						for t = 1, used do
							local tick = ticks[t]
							if
								math.abs(tick.label.Position.Y.Offset + TICK_HEIGHT // 2 - y) < LABEL_SPACING
							then
								tick.label.Visible = false
							end
						end
					end
				end
				if not nextLandmark and notch.height > altitude + 0.5 then
					nextLandmark, nextIndex = notch, i
				end
			end
			if nextLandmark then
				nextName.Text = string.upper(Landmarks[nextIndex].name)
				nextDistance.Text = `{Screen.format(nextLandmark.height - altitude)}m to go`
			else
				nextName.Text, nextDistance.Text = "MOON GATE", "reached"
			end
			local rounded = math.round(altitude)
			if rounded ~= drawnAltitude then
				drawnAltitude = rounded
				readout.Text = Screen.format(rounded) .. "m"
			end
			fitReadout()
			if now >= nextCapturesCheck then
				nextCapturesCheck = now + 1
				if capturesShowing() ~= capturesSeen then
					capturesSeen = not capturesSeen
					if relayout then
						relayout()
					end
				end
			end
			-- While the climb is moving the pet does a goofy 1 px hop on the line (held still under Reduce Motion).
			local climbing = lastAltitude ~= nil and math.abs(altitude - lastAltitude) > 0.01
			lastAltitude = altitude
			local bob = if climbing and not Screen.reduceMotion then math.floor(now * 8) % 2 else 0
			if bob ~= petBob then
				petBob = bob
				pet.box.Position = UDim2.fromOffset(G.petCenter, half - bob)
			end
			for _, marker in markers do
				drawMarker(marker, points)
				marker.pet.box.Visible = height >= G.spineTop + PetMarkers.size + 4
			end
		end,
		destroy = function()
			for _, marker in markers do
				stop(marker)
			end
		end,
	}
end

return AltitudeBar
