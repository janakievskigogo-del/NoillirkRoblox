--!strict
-- The same animated altitude drives the world, ruler ticks and local readout. The ruler is laid out
-- on the shared AltitudeCurve (a fixed number of pixels per effective point), so every answer scrolls
-- it by its tier's share whether the climb starts at 0 m, in the village, or past 20,000 m.
--
-- The ruler floats on the open sky: there is no panel behind it or its header. Every mark is ivory or gold
-- wrapped in a midnight-navy (#0F172A) outline, so it stays sharp over bright cloud, golden sunset, snow,
-- storm and deep space alike. The local climber's equipped pet rides the line itself as the altitude marker
-- (there are no dots), with the gold altitude pill beside it; rival climbers ride the line as small pets.
--
-- Only the biome and gate milestones (shared Landmarks) carry labels, metres over name on a gold rung; every
-- other interval is a plain tick. When a climb passes a milestone whose Feather bonus the server credited, the
-- milestone (and the pill riding over it) flashes gold and the credited Feathers float up beside the pet.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local AltitudeCurve = require(Shared.AltitudeCurve)
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Landmarks = require(Shared.Landmarks)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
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
-- Milestone labels: two outlined lines (metres over the name) centred on the gold rung, at one fitted size.
local MILESTONE_LINE = 12
local MILESTONE_MIN, MILESTONE_MAX = 8, 12
-- Milestone label blocks closer than this (centre to centre) would touch, so the upper one is dropped.
local LABEL_SPACING = 2 * MILESTONE_LINE + 2
-- Passing a credited milestone: a crisp golden flash on its rung, label and the pill, easing out over
-- FLASH_SECONDS, and a pop of the credited Feathers rising POP_RISE px beside the pet over POP_SECONDS.
local FLASH_SECONDS = 0.9
local FLASH_GOLD = Color3.fromHex("#FFF3B0")
local POP_SECONDS, POP_RISE, POPS = 1.3, 28, 2
-- The reveal's pixel feather as runs of 2 px cells: { x, y, width } in cells.
local FEATHER_RUNS =
	{ { 5, 0, 2 }, { 4, 1, 3 }, { 3, 2, 3 }, { 2, 3, 3 }, { 1, 4, 3 }, { 1, 5, 1 }, { 0, 6, 1 } }
local PIXELS_PER_POINT = 2
local TICK_POINTS = 14 -- about one tick per 28 px of ruler
local NICE = { 1, 2, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }
-- While the question card is open the ruler fades by the same 35% as the world's tint behind the card.
local DIM = 0.35
-- Layers (ZIndexBehavior.Sibling): navy backings sit under the spine, whose outline sits under every fill,
-- so ticks and rungs join the line seamlessly.
local Z_BACKING, Z_SPINE, Z_TICK, Z_MARK, Z_RIVAL, Z_PILL, Z_PET, Z_HEADER = 1, 2, 3, 4, 5, 6, 7, 8

-- Fixed plain tick values (never labelled: only milestones are), evenly spread along the curve and rounded to a
-- step that suits each height, with a shorter minor tick halfway between each pair.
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
type Tick = { backing: Frame, bar: Frame }
type Minor = { backing: Frame, bar: Frame }
type Notch = {
	backing: Frame,
	bar: Frame,
	metres: TextLabel,
	name: TextLabel,
	height: number,
	flash: number, -- seconds into its golden flash (FLASH_SECONDS = idle)
	glowing: boolean,
}
type Pop = {
	root: Frame,
	scale: UIScale,
	label: TextLabel,
	stroke: UIStroke,
	cells: { Frame },
	age: number,
	lift: number,
}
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
	local framed = Screen.skin ~= nil
	if framed then
		-- The spine is drawn as a 10 px climbing pole, so the rungs start at its edge.
		G.tickX += 4
		G.labelX += 4
	end
	-- Above the round and reveal screens in the same layer (the reveal's dim shade included), like the HUD: only
	-- the ruler's own dim fades it.
	local root = Screen.frame(parent, { Name = "AltitudeRuler", AnchorPoint = Vector2.new(1, 0), ZIndex = 2 })

	-- Everything the dim fades: each entry is an instance, a transparency property and its resting value. Pooled
	-- instances register once when created, so fading never creates anything.
	local faded: { { any } } = {}
	local fade = 0
	local poles: { GuiObject } = {} -- boxes with location art, which fades with them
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
		for _, box in poles do
			Screen.fade(box, fade)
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
		local label = outlined(Screen.label(root, text, {
			Name = "Milestone",
			Font = font,
			TextColor3 = colour,
			MaxTextSize = MILESTONE_MAX,
			Size = UDim2.new(1, -G.labelX - 3, 0, MILESTONE_LINE),
			TextXAlignment = Enum.TextXAlignment.Left,
			Visible = false,
			ZIndex = Z_MARK,
		}))
		-- One line at the size fitMilestones picks for the column (never scaled or wrapped).
		label.TextScaled = false
		label.TextWrapped = false
		local limits = label:FindFirstChildWhichIsA("UITextSizeConstraint") :: UITextSizeConstraint
		limits.MinTextSize = MILESTONE_MIN
		return label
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
			-- The Cracked Egg has one marker for all of its stages.
			local marker = PetMarkers.markers[id] or PetMarkers.markers[Catalog.mascot(id).id]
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

	Screen.dress(spine, "pole", { cell = 2 })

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
	Screen.dress(pill, "rim", { cell = 2, outset = 6 })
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

	if framed then
		Screen.dress(nextPanel, "plate", { deco = 0, seed = 9, cell = 2, outset = 8 })
		track(nextPanel, "BackgroundTransparency")
		nextName.Font = Theme.Title
		for _, label in { nextName, nextDistance } do
			label.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	poles = { spine, pill, nextPanel }

	-- Milestone rungs: a gold bar off the spine with its metres (ivory) over its name (gold), never a dot.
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
		notches[i] = {
			backing = backing,
			bar = bar,
			metres = markLabel(Screen.format(landmark.height) .. "m", IVORY, Theme.Mono),
			name = markLabel(landmark.name, GOLD, Theme.BodyBold),
			height = landmark.height,
			flash = FLASH_SECONDS,
			glowing = false,
		}
	end
	-- Every milestone line shares the largest size (MILESTONE_MAX down to MILESTONE_MIN) at which all of them fit
	-- the label column: 12 px on the wide ruler, 9 px on a narrow phone ruler.
	local fitColumn = -1
	local function fitMilestones(column: number)
		if column == fitColumn then
			return
		end
		fitColumn = column
		local size = MILESTONE_MIN
		for candidate = MILESTONE_MAX, MILESTONE_MIN, -1 do
			local fits = true
			for _, notch in notches do
				for _, label in { notch.metres, notch.name } do
					local bounds =
						TextService:GetTextSize(label.Text, candidate, label.Font, Vector2.new(1000, 100))
					fits = fits and bounds.X <= column
				end
			end
			if fits then
				size = candidate
				break
			end
		end
		for _, notch in notches do
			notch.metres.TextSize, notch.name.TextSize = size, size
		end
	end

	-- Pooled Feather pops: the credited amount and the reveal's pixel feather, floating up above the pill.
	local pops: { Pop } = {}
	for _ = 1, POPS do
		local popRoot = Screen.frame(root, {
			Name = "MilestonePop",
			AnchorPoint = Vector2.new(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 18),
			Visible = false,
			ZIndex = Z_HEADER,
		})
		local scale = Ui.make("UIScale", { Parent = popRoot })
		local row = Ui.list(Enum.FillDirection.Horizontal, 3) :: UIListLayout
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.Parent = popRoot
		local label = Screen.label(popRoot, "", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 18),
			Font = Theme.Title,
			TextColor3 = GOLD,
			MaxTextSize = 14,
			LayoutOrder = 1,
		})
		label.TextScaled = false
		label.TextWrapped = false
		label.TextSize = 14
		local stroke = Ui.make("UIStroke", {
			Color = NAVY,
			Thickness = TEXT_STROKE,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
			LineJoinMode = Enum.LineJoinMode.Round,
			Parent = label,
		})
		local icon = Screen.frame(popRoot, { Size = UDim2.fromOffset(16, 16), LayoutOrder = 2 })
		local cells: { Frame } = {}
		for _, run in FEATHER_RUNS do
			-- A navy backing one pixel proud of each gold run outlines the feather.
			table.insert(
				cells,
				Screen.frame(icon, {
					BackgroundTransparency = 0,
					BackgroundColor3 = NAVY,
					Position = UDim2.fromOffset(run[1] * 2, run[2] * 2),
					Size = UDim2.fromOffset(run[3] * 2 + 2, 4),
					ZIndex = 1,
				})
			)
			table.insert(
				cells,
				Screen.frame(icon, {
					BackgroundTransparency = 0,
					BackgroundColor3 = GOLD,
					Position = UDim2.fromOffset(run[1] * 2 + 1, run[2] * 2 + 1),
					Size = UDim2.fromOffset(run[3] * 2, 2),
					ZIndex = 2,
				})
			)
		end
		table.insert(pops, {
			root = popRoot,
			scale = scale,
			label = label,
			stroke = stroke,
			cells = cells,
			age = POP_SECONDS,
			lift = 0,
		})
	end
	-- Milestone heights the latest settled answer credited a bonus for -> the Feathers credited (Remotes payload).
	local pending: { [number]: number } = {}
	-- The altitude the previous update drew, so a crossing is caught whatever the frame step.
	local crossFrom: number? = nil

	local ticks: { Tick } = {}
	local minors: { Minor } = {}
	local tickColor, minorColor, edgeColor = IVORY, IVORY, NAVY
	if framed then
		-- Rungs in the location's metal.
		Screen.skin.follow(root, function()
			tickColor, minorColor, edgeColor = Screen.skin.metal()
			for i, tick in ticks do
				tick.bar.BackgroundColor3, tick.backing.BackgroundColor3 = tickColor, edgeColor
				minors[i].bar.BackgroundColor3, minors[i].backing.BackgroundColor3 = minorColor, edgeColor
			end
		end)
	end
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
			BackgroundColor3 = edgeColor,
			ZIndex = Z_BACKING,
		})
		local bar = solid({
			Name = "Tick",
			Size = UDim2.fromOffset(G.majorLength, 3),
			BackgroundColor3 = tickColor,
			ZIndex = Z_TICK,
		})
		table.insert(ticks, { backing = backing, bar = bar })
		local minorBacking = solid({
			Name = "MinorTick",
			Size = UDim2.fromOffset(G.minorLength + 2, 3),
			BackgroundColor3 = edgeColor,
			ZIndex = Z_BACKING,
		})
		local minorBar = solid({
			Name = "MinorTick",
			Size = UDim2.fromOffset(G.minorLength, 1),
			BackgroundColor3 = minorColor,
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

	local rulerWidth = AltitudeBar.width(math.huge)
	-- The golden flash: the rung reaches across the ruler and the rung and label brighten, then ease back.
	local function paintFlash(notch: Notch, glow: number, reduced: boolean)
		local reach = if reduced then 0 else glow
		local length = G.rungLength + math.floor((rulerWidth - G.tickX - 2 - G.rungLength) * reach + 0.5)
		notch.bar.Size = UDim2.fromOffset(length, 3)
		notch.backing.Size = UDim2.fromOffset(length + 2, 5)
		notch.bar.BackgroundColor3 = GOLD:Lerp(FLASH_GOLD, glow)
		notch.name.TextColor3 = GOLD:Lerp(FLASH_GOLD, glow)
		notch.metres.TextColor3 = IVORY:Lerp(GOLD, glow)
	end
	local pillGlow = 0
	local function spawnPop(feathers: number)
		-- Reuse the oldest pop; one that starts while another is still young floats in above it.
		local pick = pops[1]
		for _, pop in pops do
			if pop.age > pick.age then
				pick = pop
			end
		end
		local young = 0
		for _, pop in pops do
			if pop ~= pick and pop.age < 0.6 then
				young += 1
			end
		end
		pick.age, pick.lift = 0, young * 18
		pick.label.Text = `+{Screen.format(feathers)}`
		pick.root.Visible = true
	end
	local function stepPops(dt: number, reduced: boolean)
		for _, pop in pops do
			if pop.age >= POP_SECONDS then
				continue
			end
			pop.age = math.min(POP_SECONDS, pop.age + dt)
			local age = pop.age
			local alpha = math.clamp(math.min(age / 0.12, (POP_SECONDS - age) / 0.4), 0, 1)
			local rise = if reduced then 0 else POP_RISE * (1 - (1 - age / POP_SECONDS) ^ 2)
			pop.root.Visible = age < POP_SECONDS
			pop.root.Position = UDim2.fromOffset(G.pillX, half - G.pillHeight // 2 - 3 - pop.lift - rise)
			-- A quick overshoot as it appears (held at full size under Reduce Motion).
			pop.scale.Scale = if reduced
				then 1
				elseif age < 0.12 then 0.6 + 0.55 * age / 0.12
				elseif age < 0.25 then 1.15 - 0.15 * (age - 0.12) / 0.13
				else 1
			pop.label.TextTransparency = 1 - alpha
			pop.stroke.Transparency = 1 - alpha
			for _, cell in pop.cells do
				cell.BackgroundTransparency = 1 - alpha
			end
		end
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
			rulerWidth = AltitudeBar.width(width)
			fitMilestones(rulerWidth - G.labelX - 3)
			for _, pop in pops do
				pop.label.TextSize = if narrow then 12 else 14
			end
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
				tick.backing.Visible, tick.bar.Visible = false, false
				minor.backing.Visible, minor.bar.Visible = false, false
			end
		end,
		-- The settled answer's milestone bonuses, as the server credited them: each flashes and pops the moment the
		-- climb passes its height. A new answer replaces the list.
		bonus = function(list: { { height: number, feathers: number } }?)
			table.clear(pending)
			for _, entry in list or {} do
				pending[entry.height] = entry.feathers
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
			local dt = math.min(now - lastClock, 0.1)
			stepFade(now - lastClock)
			lastClock = now
			local reduced = Screen.reduceMotion
			local points = AltitudeCurve.points(altitude)
			local first, last = G.spineTop + 4, height - 6
			-- Bars stay out from under the pet; milestone labels stay clear of the pill.
			local petReach = PET_SIZE // 2 + 1
			local labelReach = G.pillHeight // 2 + MILESTONE_LINE + 2
			local used = 0
			for _, mark in TICKS do
				local y = rowFor(points, mark.points)
				if y >= first and y <= last and used < tickCount then
					used += 1
					local tick = ticks[used]
					local clear = math.abs(y - half) > petReach
					tick.backing.Visible, tick.bar.Visible = clear, clear
					tick.backing.Position = UDim2.fromOffset(G.tickX - 1, y - 2)
					tick.bar.Position = UDim2.fromOffset(G.tickX, y - 1)
				end
			end
			for i = used + 1, tickCount do
				local tick = ticks[i]
				tick.backing.Visible, tick.bar.Visible = false, false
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
			-- Milestone rungs sit at their true heights (passing behind the pet). Their two-line labels show only
			-- clear of the pill, the header and the foot, and a label block that would touch the one below it is
			-- dropped (the rung stays). Passing a milestone whose bonus was credited starts its flash and pop.
			local lastLabelY = -math.huge
			local nextLandmark: Notch? = nil
			local nextIndex = 0
			local brightest = 0
			for i, notch in notches do
				local credited = pending[notch.height]
				if credited and crossFrom and crossFrom < notch.height and altitude >= notch.height then
					pending[notch.height] = nil
					notch.flash = 0
					spawnPop(credited)
					if notch.height < Config.MaxAltitude then
						Sounds.bell()
					end
				end
				local glow = 0
				if notch.flash < FLASH_SECONDS then
					notch.flash = math.min(FLASH_SECONDS, notch.flash + dt)
					glow = if notch.flash >= FLASH_SECONDS
						then 0
						elseif reduced then 1
						else (1 - notch.flash / FLASH_SECONDS) ^ 2
				end
				if glow > 0 or notch.glowing then
					notch.glowing = glow > 0
					paintFlash(notch, glow, reduced)
				end
				brightest = math.max(brightest, glow)
				local y = rowFor(points, AltitudeCurve.points(notch.height))
				local shown = y >= first and y <= last
				notch.backing.Visible, notch.bar.Visible = shown, shown
				local labelled = shown
					and y - MILESTONE_LINE >= G.spineTop
					and y + MILESTONE_LINE <= height
					and math.abs(y - half) > labelReach
					and math.abs(y - lastLabelY) >= LABEL_SPACING
				notch.metres.Visible, notch.name.Visible = labelled, labelled
				if shown then
					notch.backing.Position = UDim2.fromOffset(G.tickX - 1, y - 2)
					notch.bar.Position = UDim2.fromOffset(G.tickX, y - 1)
				end
				if labelled then
					lastLabelY = y
					notch.metres.Position = UDim2.fromOffset(G.labelX, y - MILESTONE_LINE)
					notch.name.Position = UDim2.fromOffset(G.labelX, y)
				end
				if not nextLandmark and notch.height > altitude + 0.5 then
					nextLandmark, nextIndex = notch, i
				end
			end
			crossFrom = altitude
			-- The pill rides right over the milestone at the moment it is passed, so it flashes with it.
			if brightest ~= pillGlow then
				pillGlow = brightest
				pill.BackgroundColor3 = GOLD:Lerp(FLASH_GOLD, brightest)
			end
			stepPops(dt, reduced)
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
