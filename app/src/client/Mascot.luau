--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local buildMascot = require(script.Parent.Mascots)
local MascotSpectacle = require(script.Parent.MascotSpectacle)
local Pixel = require(script.Parent.Mascots.Pixel)
local PrimeClouds = require(script.Parent.Mascots.PrimeClouds)
local PrimeFlight = require(script.Parent.Mascots.PrimeFlight)
local buildBalloons = require(script.Parent.Balloons)
local Art = require(script.Parent.World.Art)
local Emotes = require(script.Parent.Emotes)
local Crown = require(script.Parent.Crown)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local DEFAULT_BALLOONS = {
	Color3.fromHex("#83BDEA"),
	Color3.fromHex("#F2C75E"),
	Color3.fromHex("#EE9FB7"),
	Color3.fromHex("#A6D6A7"),
}

local Mascot = {}
local HOME_SCALE = 1.45
local PRIME_POSITION_OMEGA = 7
local BODY_ART = Rect.new(-75, -60, 75, 52)
local MOON_IDLE_ART = Rect.new(-83, -105, 104, 55)
-- These silhouettes include the posed wings and tail in both showcase modes.
local WIDE_ART: { [string]: Rect } = {
	Albatross = Rect.new(-108, -40, 108, 91),
	GoldenEagle = Rect.new(-82, -90, 70, 62),
	Axolotl = Rect.new(-46, -80, 46, 46),
	Phoenix = Rect.new(-187, -190, 177, 205),
}
-- Stage-local extents across both poses, including the attached wakes and lure effects.
local SHOWCASE_ART: { [string]: Rect } = {
	Albatross = Rect.new(-140, -42, 114, 174),
	Phoenix = Rect.new(-187, -190, 177, 205),
	AstralSovereign = Rect.new(-116, -128, 94, 86),
	BoneDragon = Rect.new(-78, -84, 120, 60),
	NoillirkPrime = Rect.new(-128, -148, 111, 85),
	GoldenEagle = Rect.new(-82, -90, 70, 62),
	Axolotl = Rect.new(-46, -80, 46, 46),
	StarAngler = Rect.new(-101, -60, 148, 77),
	-- The tall kentongan plus his overhead wind-up and level smash.
	TungTungSahur = Rect.new(-80, -102, 95, 58),
}
-- Home includes the full idle sweep of the wings and tail, with room for sway and bob.
local HOME_IDLE_ART: { [string]: Rect } = {
	AstralSovereign = Rect.new(-117, -89, 82, 73),
	NoillirkPrime = Rect.new(-96, -117, 102, 69),
	Phoenix = Rect.new(-160, -138, 170, 157),
}
local ROYAL_IDLE_ART: { [string]: Rect } = {
	Phoenix = Rect.new(-148, -130, 156, 144),
	AstralSovereign = Rect.new(-102, -75, 73, 63),
	NoillirkPrime = Rect.new(-81, -96, 81, 57),
	TungTungSahur = Rect.new(-23, -58, 36, 55),
}
-- Model pixels to centre the art over its rise line in the full climb pose.
local CLIMB_CENTER_SHIFT: { [string]: Vector2 } = {
	NoillirkPrime = Vector2.new(7, -24),
}
local STATIC_CLIMB_BODY: { [string]: boolean } = {
	Albatross = true,
	AstralSovereign = true,
	BoneDragon = true,
	GoldenEagle = true,
	Macaw = true,
	MoonFisher = true,
	NoillirkPrime = true,
	Owl = true,
	Phoenix = true,
	PrismOwl = true,
	SkyDragon = true,
	Stork = true,
}

-- These builders cross-fade folded insect wings. Other builders
-- use Pixel.fade for lamps, exhaust or sparks, which keep their own static pose.
local FOLDED_WINGS: { [string]: boolean } = {
	Bumblebee = true,
	Dragonfly = true,
	Ladybug = true,
	Monarch = true,
}

local function frozenWings(model: Frame, id: string): ((number) -> ())?
	if id == "Satellite" then
		local arrays = {}
		for _, child in model:GetChildren() do
			if child.Name == "SolarArrays" then
				table.insert(arrays, child)
			end
		end
		if #arrays > 0 then
			return function(alpha)
				for _, layer in arrays do
					Pixel.fade(layer, alpha)
				end
			end
		end
	end
	if not FOLDED_WINGS[id] then
		return nil
	end
	return Pixel.frozenFade(model)
end

function Mascot.wideArtBounds(id: string): Rect?
	return WIDE_ART[id]
end

function Mascot.royalIdleBounds(id: string): Rect?
	return ROYAL_IDLE_ART[id]
end

function Mascot.fitShowcase(bounds: Rect, size: Vector2): (number, Vector2)
	-- Leave eight pixels for bob and sway and keep clear of the 48-pixel control row.
	local artWidth, artHeight = math.max(0, size.X - 16), math.max(0, size.Y - 64)
	local scale = math.min(1.85, artWidth / bounds.Width, artHeight / bounds.Height)
	return scale, Vector2.new(0, 8 + artHeight / 2) - (bounds.Min + bounds.Max) * (scale / 2)
end

local function homeArtOffset(bounds: Rect, scale: number): Vector2
	return Vector2.new(math.round(-(bounds.Min.X + bounds.Max.X) * scale / 2), 0)
end

-- The opening drop's pose, in pixels of the pet's own art: up above its perch, lean in degrees, legs tucked in, balloons
-- trailing above. `still` (0-1) takes away its idle floating; `center` (0-1) holds it mid-screen instead of on its perch.
export type Entrance = {
	up: number,
	lean: number,
	tuck: number,
	trail: number,
	still: number,
	center: number,
}

function Mascot.create(parent: Instance)
	local root = Screen.frame(parent, { Name = "Mascot" })
	local displayScale: UIScale = Ui.make("UIScale", { Parent = root })
	-- A lobby scene (Screens/Hatch) that takes over the pose the update has just made, and the scale it returns to.
	local performer: ((number) -> ())? = nil
	local entrance: Entrance? = nil
	local held = 0 -- s of idle motion the entrance has held back
	local legs: { { frame: GuiObject, rest: UDim2 } } = {}
	local legsOf: Instance? = nil
	local restScale = 1
	local stage = Screen.frame(root, { Size = UDim2.fromOffset(1, 1), ZIndex = 3 })
	local stageScale: UIScale = Ui.make("UIScale", { Parent = stage })
	local body = Screen.frame(stage, { Name = "StageBody", Size = UDim2.fromOffset(1, 1), ZIndex = 3 })
	-- The bath hides what is under water: the stage then hangs in a window that ends below the bath's rim.
	local window =
		Screen.frame(root, { Name = "Window", ClipsDescendants = true, Visible = false, ZIndex = 3 })
	local windowAt = Vector2.zero
	local emotes = Emotes.actor(root)
	local starter = Config.Mascots[1].id
	local model, animate = buildMascot(body, starter)
	-- The crown of whoever is first on a TOP 100 board; its place is marked while the pet is at rest.
	local crownAt, champion = Crown.anchor(model, starter), nil :: string?
	local function wearCrown()
		Crown.wear(crownAt, champion)
		-- The capybara's climbing orange bounces right where the crown sits.
		local yuzu = stage:FindFirstChild("Yuzu", true)
		if yuzu and yuzu:IsA("GuiObject") then
			yuzu.Visible = champion == nil
		end
	end
	local bundle: typeof(buildBalloons(root))? = nil
	local profileSkin, profileMascot = Config.Skins[1].id, starter
	local fuse: number? = nil -- share of the answer clock left
	local baseStageScale = Config.DefaultMascotStageScale
	local onHome = false
	local homeArt: Rect? = nil
	local baseOffsetX = 0
	local climbShift = Vector2.zero
	local appliedShift = Vector2.zero
	local function placeStage(climbAlpha: number)
		-- Rounded so the pixel art stays on whole pixels as the climb pose blends in.
		local shift = climbShift * (climbAlpha * stageScale.Scale)
		appliedShift = Vector2.new(math.round(shift.X), math.round(shift.Y))
		stage.Position =
			UDim2.fromOffset(baseOffsetX + appliedShift.X + windowAt.X, appliedShift.Y + windowAt.Y)
	end
	local function layoutStage()
		local scale = baseStageScale * (if onHome then HOME_SCALE else 1)
		local offset = if onHome and homeArt then homeArtOffset(homeArt, scale) else Vector2.zero
		stageScale.Scale = scale
		baseOffsetX = offset.X
		stage.Position =
			UDim2.fromOffset(baseOffsetX + appliedShift.X + windowAt.X, appliedShift.Y + windowAt.Y)
	end
	-- Shows the pet down to `low` (the root's units) only, or whole again.
	local WINDOW = 900
	local function cut(low: number?)
		local at = if low then Vector2.new(WINDOW, WINDOW) else Vector2.zero
		if low then
			local size = UDim2.fromOffset(WINDOW * 2, WINDOW + math.round(low))
			if window.Size ~= size then
				window.Position, window.Size = UDim2.fromOffset(-WINDOW, -WINDOW), size
			end
		end
		if at ~= windowAt then
			windowAt = at
			window.Visible = low ~= nil
			stage.Parent = if low then window else root
			layoutStage()
		end
	end
	-- Lays the entrance pose over the one the update has just made.
	local function pose(at: Entrance)
		if legsOf ~= model then
			legsOf = model
			table.clear(legs)
			for _, part in model:GetDescendants() do
				if part.Name == "Leg" and part:IsA("GuiObject") then
					table.insert(legs, { frame = part, rest = part.Position })
				end
			end
		end
		for _, leg in legs do
			leg.frame.Position = leg.rest - UDim2.fromOffset(0, at.tuck)
		end
		local up = (at.up - (if #legs > 0 then at.tuck else 0)) * stageScale.Scale * restScale
		root.Position -= UDim2.fromOffset(root.Position.X.Offset * at.center, up)
		root.Rotation = at.lean
	end
	-- Pooled burst pixels: created once, recoloured per mascot, never per frame.
	local particles = {}
	for i = 1, 32 do
		local pixel = Art.box(root, 0, 0, 3 + i % 3, 3 + i % 3, DEFAULT_BALLOONS[i % 4 + 1])
		pixel.Visible, pixel.ZIndex = false, 5
		particles[i] = pixel
	end
	-- Spectacle grows with rarity: more and bigger trail pixels.
	local burstCount, burstSize = #particles, 1
	local trail: { Color3 } = DEFAULT_BALLOONS
	local function paint(colors: { Color3 })
		for i, pixel in particles do
			pixel.BackgroundColor3 = colors[i % #colors + 1]
		end
	end
	local function accessoryCost(): number
		-- Reserve the full balloon bundle and three objects for what an emote adds.
		return 3 + (if bundle then bundle.cost else 0)
	end
	local function style(id: string)
		local def = Catalog.mascot(id)
		local rank = Catalog.rank(def.rarity)
		trail = def.trail or DEFAULT_BALLOONS
		burstCount = math.min(#particles, 8 + rank * 3)
		burstSize = 0.8 + rank * 0.1
		baseStageScale = def.stageScale or Config.DefaultMascotStageScale
		homeArt = HOME_IDLE_ART[id]
		climbShift = CLIMB_CENTER_SHIFT[id] or Vector2.zero
		appliedShift = Vector2.zero
		layoutStage()
		if def.flight == "balloon_assisted" then
			if not bundle then
				local created = buildBalloons(root)
				created.skin(profileSkin)
				created.clock(fuse)
				bundle = created
			end
		elseif bundle then
			bundle.destroy()
			bundle = nil
		end
	end

	style(profileMascot)
	emotes.pet(starter, model, baseStageScale)
	local spectacle = MascotSpectacle.create(stage, profileMascot, accessoryCost())
	local count = Config.StartBalloons
	local activeBurst = 0
	local cheerUntil = -1
	-- An emote asked for during a climb waits for the landing, but not for long.
	local waiting: { { id: string, options: Emotes.Options?, hit: boolean, till: number } } = {}
	local emoteScale: UIScale = Ui.make("UIScale", { Parent = body })
	local popAt = -1
	local launchAt = -1
	local elapsed = 0
	-- Glide from the current perch to the next stage position on both axes.
	local perchX, perchFrom, perchTarget, perchStart, perchSeconds = 0, 0, 0, 0, 0.28
	-- Hover freedom: 1 in the air. A pet standing on a board barely sways, so its paws stay on the beam.
	local loose, standing = 1, false
	local perchY: number? = nil
	local perchFromY: number? = nil
	local perchTargetY: number? = nil
	local primePosition: Vector2? = nil
	local primeVelocity = Vector2.zero
	local primeFlightOrigin: Vector2? = nil
	local primeFlightCenterY = 0
	local primeStartedAt: number? = nil
	-- Noillirk Prime's cloud climb: what the next ascent flies, the running plan and the clouds it uses.
	local cloudTrip: { trips: number, seed: number, limit: (() -> number?)? }? = nil
	local cloudPlan: PrimeFlight.Plan? = nil
	local cloudKey, cloudWait = "", 0
	local seenScale, cloudFrom = 1, 1 -- the size last drawn, and the one a climb grows from
	local cloudPool: PrimeClouds.Controller? = nil
	-- Answer-scaled lateral S-curve while climbing (pixels from center); 0 under Reduce Motion.
	local driftX = 0
	local driftVel, driftAt, aim = 0, 0, 0 -- lateral velocity (px/s), last drift tick, Star Angler pitch
	local weave = 0 -- Star Angler: 0..1 blend of the gameplay weave
	local facing = 1 -- Star Angler: 1 faces right, -1 faces left (sprite mirrored in place)
	local function faceTo(side: number)
		if facing ~= side then
			Pixel.mirror(model)
			facing = side
		end
	end
	local tilt = 0
	local phoenixBank = 0 -- Phoenix: -1..1 share of its lean given to banking into the drift
	local crowned = false
	local burstX, burstY = 0, -66
	local poppedBalloon = 0
	local refill = false
	-- Balloons pop their own way, and new ones wait until that has been seen.
	local ownPop = false
	local lastClimb = 0
	local stillClimbUntil = -1
	local staticState: Pixel.State? = nil
	local fadeFrozenWings: ((number) -> ())? = nil
	local function clearBurst()
		activeBurst = 0
		for _, pixel in particles do
			pixel.Visible = false
		end
	end
	local function endEmotes()
		table.clear(waiting)
		emotes.stop()
		cut(nil)
		body.Position, body.Rotation, emoteScale.Scale = UDim2.fromOffset(0, 0), 0, 1
		if bundle then
			bundle.root.Position = UDim2.fromOffset(0, 0)
		end
	end
	local function startEmote(id: string, options: Emotes.Options?, hit: boolean)
		if lastClimb > 0.07 then
			if #waiting < 2 then
				table.insert(waiting, { id = id, options = options, hit = hit, till = elapsed + 5 })
			end
		elseif hit then
			emotes.hit(id, elapsed, options)
		else
			emotes.play(id, elapsed, options)
		end
	end
	local function endCloudClimb()
		if cloudPlan then
			cloudPlan, cloudKey = nil, ""
			displayScale.Scale = restScale
			local rig = PrimeFlight.rigs[model]
			if rig then
				rig.pose = nil
			end
			if cloudPool then
				cloudPool.hide()
			end
		end
	end
	-- Flies the rig along its plan and returns the pivot, or nil when this mascot has no cloud rig.
	local function flyClouds(
		age: number,
		duration: number,
		origin: Vector2,
		target: Vector2,
		dt: number
	): Vector2?
		local rig, trip = PrimeFlight.rigs[model], cloudTrip
		local size = if parent:IsA("GuiObject") then parent.AbsoluteSize else Vector2.zero
		if not rig or not trip or size.X < 1 or size.Y < 1 then
			return nil
		end
		local scale = restScale * stageScale.Scale
		local pivot = Vector2.new(stage.Position.X.Offset, stage.Position.Y.Offset) * restScale
		-- While a phone player types, the pet waits small in a corner: it takes off from the open sky beside its perch.
		local side = size.X * (if size.X < size.Y then 0.1 else 0.17)
		local rise = size.Y * 0.055
		local start = Vector2.new(
			math.clamp(origin.X, target.X - side, target.X + side),
			math.clamp(origin.Y, target.Y - rise, target.Y + rise)
		)
		local limit = if trip.limit then trip.limit() else nil
		-- Until take-off the plan follows every layout change; after that only a new screen size redraws it.
		local key = `{size.X}:{size.Y}:{math.round(scale * 200)}`
		if age <= 0 then
			key ..= `:{math.round(origin.X)}:{math.round(origin.Y)}:{math.round(target.X)}:{math.round(
				target.Y
			)}:{limit}`
		end
		local running = cloudPlan
		local pool = cloudPool or PrimeClouds.create(parent)
		cloudPool = pool
		if not running then
			cloudWait = math.min(age, 0)
			cloudFrom = seenScale
		end
		local fits = running ~= nil and (key == cloudKey or (age > 0 and cloudKey:find(key, 1, true) ~= nil))
		local plan = if running and fits
			then running
			else PrimeFlight.plan(rig, {
				width = size.X,
				height = size.Y,
				scale = scale,
				start = start + pivot,
				home = target + pivot,
				limit = limit,
			}, trip.trips, trip.seed)
		if not fits then
			cloudPlan, cloudKey = plan, key
			pool.prepare(plan)
		end
		if age < 0 then
			local u = if cloudWait < 0 then math.clamp(1 - age / cloudWait, 0, 1) else 1
			u = u * u * (3 - 2 * u)
			rig.pose = { wind = u }
			displayScale.Scale = cloudFrom + (restScale - cloudFrom) * u
			pool.update(plan, 0, dt, nil)
			return origin:Lerp(start, u)
		end
		displayScale.Scale = restScale
		local t = age * plan.seconds / duration
		local head, shape = PrimeFlight.at(plan, t)
		rig.pose = shape
		-- A late layout change is eased in over the flight.
		local late = (target + pivot - plan.view.home) * math.clamp(t / plan.seconds, 0, 1)
		local place = head - rig.joints[1] * scale - pivot + late
		local joints = shape.joints
		local fluke = joints and joints[#rig.joints]
		pool.update(plan, t, dt, if fluke then place + pivot + fluke * scale else nil)
		return Vector2.new(math.round(place.X), math.round(place.Y))
	end
	local function colors(skin: string, mascot: string)
		if skin ~= profileSkin then
			profileSkin = skin
			if bundle then
				bundle.skin(skin)
			end
		end
		if mascot ~= profileMascot then
			spectacle.destroy()
			endCloudClimb()
			endEmotes()
			model:Destroy()
			style(mascot)
			model, animate = buildMascot(body, mascot)
			emotes.pet(mascot, model, baseStageScale)
			crownAt = Crown.anchor(model, mascot)
			facing = 1
			spectacle = MascotSpectacle.create(stage, mascot, accessoryCost())
			-- After the spectacle: a crown takes nothing from the frames a pet may use.
			wearCrown()
			staticState = nil
			fadeFrozenWings = nil
			primePosition = nil
			primeFlightOrigin, primeStartedAt = nil, nil
			popAt, launchAt = -1, -1
			clearBurst()
			profileMascot = mascot
		end
	end
	return {
		colors = colors,
		drift = function(x: number)
			local value = if Screen.reduceMotion then 0 else x
			local now = os.clock()
			local span = now - driftAt
			if span > 0 and span < 0.25 then
				local velocity = (value - driftX) / span
				driftVel += (velocity - driftVel) * 0.35
			else
				driftVel = 0
			end
			driftAt, driftX = now, value
		end,
		-- Noillirk Prime only: its next timed ascent makes this many trips through the clouds. Everyone with the same
		-- seed sees the same clouds; nil keeps the plain climb. `limit` tells how far right of the centre the sky is open.
		clouds = function(trips: number?, seed: string?, limit: (() -> number?)?)
			local number = PrimeFlight.seed(seed or "")
			-- A reveal that is sent again must not restart the climb it belongs to.
			if cloudPlan and cloudTrip and cloudTrip.trips == trips and cloudTrip.seed == number then
				return
			end
			endCloudClimb()
			cloudTrip = if trips then { trips = trips, seed = number, limit = limit } else nil
		end,
		destroy = function()
			spectacle.destroy()
			if cloudPool then
				cloudPool.destroy()
			end
			root:Destroy()
		end,
		perform = function(act: ((number) -> ())?)
			performer = act
			if not act then
				displayScale.Scale = restScale
			end
		end,
		-- The opening drop poses the pet every frame; nil hands it back at rest.
		enter = function(at: Entrance?)
			entrance = at
			if not at then
				for _, leg in legs do
					leg.frame.Position = leg.rest
				end
				table.clear(legs)
				legsOf = nil
				root.Rotation = 0
			end
		end,
		puppet = function(): { [string]: any }
			return {
				root = root,
				rest = restScale,
				display = displayScale,
				stage = stageScale,
				body = body,
				squash = emoteScale,
				model = model,
				balloons = if bundle then bundle.root else nil,
			}
		end,
		cancelFlight = function()
			endCloudClimb()
			cloudTrip = nil
			lastClimb, tilt, driftX, driftVel, aim, weave, phoenixBank = 0, 0, 0, 0, 0, 0, 0
			faceTo(1)
			local easePrime = profileMascot == "NoillirkPrime" and not Screen.reduceMotion
			if not easePrime then
				placeStage(0)
			end
			popAt, launchAt, cheerUntil, stillClimbUntil = -1, -1, -1, -1
			staticState = nil
			spectacle.update(0, elapsed, 0, 0)
			body.Position, body.Rotation = UDim2.fromOffset(0, 0), 0
			if profileMascot == "NoillirkPrime" then
				primeFlightOrigin, primeStartedAt = nil, nil
				model:SetAttribute("PrimeLift", 0)
				model:SetAttribute("PrimeProgress", 0)
				model:SetAttribute("PrimePathProgress", nil)
			end
			if not easePrime then
				animate(0, "idle")
			end
			clearBurst()
		end,
		-- Plays an emote. `options` says who it is meant for and what the card reads.
		emote = function(id: string, options: Emotes.Options?)
			startEmote(id, options, false)
		end,
		-- Somebody else's emote lands on this pet.
		struck = function(id: string, options: Emotes.Options?)
			startEmote(id, options, true)
		end,
		quiet = endEmotes,
		-- Whether an emote would start right away.
		calm = function(): boolean
			return lastClimb <= 0.07
		end,
		emoting = function(): boolean
			return emotes.busy(elapsed)
		end,
		-- For the pet across: this one's face, its middle and half its width, in screen pixels.
		face = emotes.face,
		half = emotes.half,
		feet = emotes.feet,
		-- What it really takes at scale 1, balloons beside it included and without the margin of `showcaseBounds`.
		drawn = function(): Rect
			local art = emotes.drawn()
			return if bundle
				then Rect.new(math.min(art.Min.X, -62), art.Min.Y, math.max(art.Max.X, 62), art.Max.Y)
				else art
		end,
		middle = function(): Vector2
			return root.AbsolutePosition
		end,
		layout = function(scale: number, home: boolean?)
			onHome = home == true
			layoutStage()
			root.Visible = scale > 0
			restScale = math.max(scale, 0.01)
			displayScale.Scale = restScale
		end,
		showcaseBounds = function(_climbing: boolean, home: boolean?, _compact: boolean?): Rect
			local localScale = baseStageScale * (if home then HOME_SCALE else 1)
			local bounds = (if home then homeArt else SHOWCASE_ART[profileMascot])
				or Mascot.wideArtBounds(profileMascot)
				or (if profileMascot == "MoonFisher" then MOON_IDLE_ART else BODY_ART)
			local offset = if home and homeArt then homeArtOffset(homeArt, localScale) else Vector2.zero
			local min, max = bounds.Min * localScale + offset, bounds.Max * localScale + offset
			if bundle then
				min = Vector2.new(math.min(min.X, -70), math.min(min.Y, -115 - bundle.tall()))
				max = Vector2.new(math.max(max.X, 70), max.Y)
			end
			return Rect.new(min, max)
		end,
		-- X is relative to screen center. An omitted Y follows the world or Shop stage.
		perch = function(x: number, seconds: number?, y: number?)
			local changed = x ~= perchTarget or y ~= perchTargetY
			if seconds == 0 then
				perchX, perchFrom = x, x
				perchY, perchFromY = y, y
				if
					changed
					and profileMascot == "NoillirkPrime"
					and primeFlightOrigin == nil
					and model:GetAttribute("PrimeExtension") == 0
				then
					primePosition = nil
				end
			end
			if changed then
				perchFrom, perchTarget, perchStart = perchX, x, elapsed
				perchFromY, perchTargetY = perchY, y
				perchSeconds = seconds or 0.28
			end
		end,
		stand = function(on: boolean)
			standing = on
		end,
		-- How far a line on the parent is under the pet's middle, at scale 1.
		over = function(y: number): number
			return (y - (perchY or root.Position.Y.Offset)) / restScale
		end,
		position = function(): Vector2
			return Vector2.new(root.Position.X.Offset, root.Position.Y.Offset)
		end,
		-- Whose board this player is first on, or nil: the pet wears that board's crown.
		champion = function(board: string?)
			if board ~= champion then
				champion = board
				wearCrown()
			end
		end,
		-- True Noillirk: the balloons morph into the prismatic crown emblem shown by the reveal.
		crown = function(on: boolean)
			crowned = on
		end,
		-- `level`: the answer's air-rush tier (4 = Sky High cheers on arrival).
		setCount = function(value: number, popped: boolean, level: number)
			-- The reduced-motion world settles its altitude immediately. Keep the successful
			-- answer's static climb pose visible for the arrival beat.
			stillClimbUntil = if level > 0 and not popped then elapsed + 1.5 else -1
			if popped then
				poppedBalloon = math.clamp(count, 1, 4)
				refill = value > count
				popAt = elapsed
				ownPop = false
				if bundle then
					ownPop = not Screen.reduceMotion
					if ownPop then
						bundle.pop(poppedBalloon, count)
					end
					local last = bundle.position(poppedBalloon)
					burstX, burstY = last.X.Offset, last.Y.Offset
					paint(DEFAULT_BALLOONS)
				end
				Sounds.play("balloon_pop")
			elseif level > 0 and profileMascot ~= "NoillirkPrime" then
				if bundle then
					if not Screen.reduceMotion then
						bundle.cheer()
					end
					burstX, burstY = 0, 10
					launchAt = elapsed
					paint(trail)
				end
				if level >= 4 then
					cheerUntil = elapsed + 1.5
				end
			end
			count = math.clamp(value, 0, 4)
		end,
		-- Share of the answer clock left, for the balloons with a fuse; nil outside a question.
		clock = function(share: number?)
			if share ~= fuse then
				fuse = share
				if bundle then
					bundle.clock(share)
				end
			end
		end,
		activeEffects = function(): number
			return if root.Visible then spectacle.activeCount() + activeBurst else 0
		end,
		update = function(
			climb: number,
			dt: number,
			time: number,
			center: number,
			previewClimb: boolean?,
			ascentAge: number?,
			ascentAlpha: number?,
			ascentDuration: number?
		): number
			elapsed = time
			if waiting[1] and (time > waiting[1].till or lastClimb <= 0.07) then
				local next = table.remove(waiting, 1) :: any
				if time <= next.till then
					startEmote(next.id, next.options, next.hit)
				end
			end
			if emotes.busy(time) and (lastClimb > 0.2 or performer or entrance) then
				emotes.stop()
			end
			local acted = emotes.step(time)
			cut(if acted then acted.cut else nil)
			if emoteScale.Scale ~= 1 and (not acted or acted.scale == 1) then
				emoteScale.Scale = 1
			end
			if bundle then
				local beside = if acted then UDim2.fromOffset(acted.x, acted.y) else UDim2.fromOffset(0, 0)
				if bundle.root.Position ~= beside then
					bundle.root.Position = beside
				end
			end
			local still = if entrance then entrance.still else 0
			held += dt * still
			local climbTarget = if climb > 3 then math.clamp(0.45 + climb / 150, 0.45, 1) else 0
			if ascentAlpha ~= nil then
				lastClimb = ascentAlpha
			elseif Screen.reduceMotion and previewClimb ~= nil then
				lastClimb = if previewClimb then 1 else 0
			else
				if Screen.reduceMotion and time < stillClimbUntil then
					climbTarget = 1
				end
				lastClimb += (climbTarget - lastClimb) * (1 - math.exp(-math.clamp(dt, 0, 1 / 15) * 7.5))
			end
			local visibleBalloons = if crowned then 0 else count
			local prime = profileMascot == "NoillirkPrime"
			if prime then
				model:SetAttribute("PrimeLift", lastClimb)
				local progress = if ascentAge
						and ascentDuration
						and ascentDuration > 0
						and ascentAge < ascentDuration
					then math.clamp(ascentAge / ascentDuration, 0, 1)
					else 0
				model:SetAttribute("PrimeProgress", progress)
				model:SetAttribute("PrimeAscentSeconds", ascentDuration)
			end
			if Screen.reduceMotion then
				endCloudClimb()
				popAt, launchAt, cheerUntil = -1, -1, -1
				perchX = perchTarget
				local y = perchTargetY or center
				perchY = y
				root.Position = UDim2.new(0.5, perchX, 0, y)
				if prime then
					primePosition, primeVelocity = Vector2.new(perchX, y), Vector2.zero
					primeFlightOrigin, primeStartedAt = nil, nil
					model:SetAttribute("PrimePathProgress", nil)
				end
				body.Position, body.Rotation = UDim2.fromOffset(0, 0), 0
				local state: Pixel.State = "idle"
				if STATIC_CLIMB_BODY[profileMascot] and lastClimb > 0.003 then
					state = "climb"
				end
				if staticState ~= state then
					if climbShift ~= Vector2.zero then
						placeStage(if state == "climb" then 1 else 0)
					end
					animate(0, state)
					fadeFrozenWings = fadeFrozenWings or frozenWings(model, profileMascot)
					staticState = state
				end
				if fadeFrozenWings then
					fadeFrozenWings(if lastClimb > 0.003 then 1 else 0)
				end
				if bundle then
					bundle.update(0, visibleBalloons, 0, false, 0)
				end
				clearBurst()
				spectacle.update(dt, time, lastClimb, ascentAge)
				MascotSpectacle.poseBody(parent)
				if performer then
					performer(time)
				end
				emotes.draw(time)
				return 0
			end
			if not prime and climbShift ~= Vector2.zero then
				placeStage(math.clamp(lastClimb, 0, 1))
			end
			spectacle.update(dt, time, lastClimb, ascentAge)
			local pop = time - popAt
			local wobble = if pop < 0.43 then math.sin(pop * 42) * (1 - pop / 0.43) * 9 else 0
			if prime and staticState == "climb" then
				placeStage(0)
			end
			staticState = nil
			local glideU = math.clamp((time - perchStart) / math.max(perchSeconds, 0.001), 0, 1)
			local blend = glideU * glideU * (3 - 2 * glideU)
			perchX = perchFrom + (perchTarget - perchFrom) * blend
			local targetY = perchTargetY or center
			local fromY = perchFromY or targetY
			local y = fromY + (targetY - fromY) * blend
			perchY = y
			loose += ((if emotes.grounded() then 0 elseif standing then 0.2 else 1) - loose) * (1 - math.exp(
				-dt * 6
			))
			local sway = loose * (1 - still)
			-- Lift tilt: the whole rig leans into the climb, harder on faster tiers.
			tilt += (lastClimb * 9 - tilt) * (1 - math.exp(-dt * 6))
			if prime then
				local target = Vector2.new(
					perchTarget + math.sin(time * 1.22) * 6 * sway,
					targetY + math.sin(time * 2.1) * 7 * sway
				)
				local position = primePosition
				local pathProgress: number? = nil
				if ascentAge and ascentDuration and ascentDuration > 0 and ascentAge < ascentDuration then
					-- Hold the live perch while waiting for ignition, even if Reveal has already relaid out.
					local origin = primeFlightOrigin or position or Vector2.new(perchX, y)
					if not primeFlightOrigin then
						primeFlightOrigin, primeFlightCenterY = origin, targetY
					end
					if ascentAge >= 0 then
						local started = primeStartedAt or ascentAge
						primeStartedAt = started
						pathProgress = math.clamp((ascentAge - started) / (ascentDuration - started), 0, 1)
					end
					local u = math.clamp((pathProgress or 0) / 0.25, 0, 1)
					local glide = u * u * (3 - 2 * u)
					-- The Shop moves its whole stage during preview. Its centre includes that offset.
					local stageOffset = if perchTargetY == nil then targetY - primeFlightCenterY else 0
					local startY = origin.Y + stageOffset
					local flying = if cloudTrip
						then flyClouds(
							ascentAge,
							ascentDuration,
							Vector2.new(origin.X, startY),
							Vector2.new(perchTarget, targetY),
							dt
						)
						else nil
					position = flying
						or Vector2.new(origin.X * (1 - glide), startY + (targetY - startY) * glide)
					primeVelocity = Vector2.zero
				elseif primeFlightOrigin then
					endCloudClimb()
					primeFlightOrigin, primeStartedAt = nil, nil
					position = position or target
				elseif position then
					local span = math.clamp(dt, 0, 1 / 15)
					if span > 0 then
						local steps = math.ceil(span * 60)
						local step = span / steps
						local decay = math.exp(-PRIME_POSITION_OMEGA * step)
						-- Exact critically damped spring for a fixed target over each substep.
						for _ = 1, steps do
							local gap = position - target
							local carry = primeVelocity + gap * PRIME_POSITION_OMEGA
							position = target + (gap + carry * step) * decay
							primeVelocity = (primeVelocity - carry * (PRIME_POSITION_OMEGA * step)) * decay
						end
					end
				else
					position, primeVelocity = target, Vector2.zero
				end
				primePosition = position
				seenScale = displayScale.Scale
				root.Position = UDim2.new(0.5, position.X, 0, position.Y)
				local lane = if parent:IsA("GuiObject") and parent.Parent
					then parent.AbsolutePosition + Vector2.new(parent.AbsoluteSize.X * 0.5, 0)
					else Vector2.zero
				model:SetAttribute("PrimeRootPosition", lane + position)
				model:SetAttribute("PrimePathProgress", pathProgress)
				body.Rotation = 0
			else
				root.Position = UDim2.new(
					0.5,
					perchX + driftX + math.sin(time * 1.22) * 6 * sway + wobble,
					0,
					y + math.sin(time * 2.1) * 7 * sway
				)
				body.Rotation = math.sin(time * 1.45) * 4 * sway + wobble - tilt
			end
			local state: Pixel.State = if pop < 0.43
				then "pop"
				elseif time < cheerUntil then "cheer"
				elseif lastClimb > 0.07 then "climb"
				else "idle"
			if not prime then
				animate(dt * (1 - still), state)
			end
			body.Position = UDim2.fromOffset(0, if prime then 0 else lastClimb * 5)
			if acted then
				body.Position += UDim2.fromOffset(
					math.round(acted.x / stageScale.Scale),
					math.round(acted.y / stageScale.Scale)
				)
				body.Rotation += math.deg(acted.turn)
				emoteScale.Scale = acted.scale
			end
			if prime then
				-- Sample the root after it moves so this frame's head leads the body.
				if dt > 0 then
					animate(dt, state)
				end
			end
			if bundle then
				bundle.update(
					time - held,
					visibleBalloons,
					lastClimb,
					pop < (if ownPop then 0.7 else 0.24) and refill,
					if pop < 0.24 then poppedBalloon else 0,
					(if entrance then entrance.trail * stageScale.Scale else 0)
						+ (if acted then acted.lift else 0)
				)
			end
			-- Gameplay only (the Shop never calls drift): Star Angler stays upright, pitches gently up and turns
			-- to face the side its S-curve drift is heading. Turns flip at the lateral turnaround.
			if profileMascot == "StarAngler" then
				local weaving = previewClimb == nil and lastClimb > 0.07 and os.clock() - driftAt < 0.5
				if weaving then
					if driftVel > 40 and facing < 0 then
						faceTo(1)
					elseif driftVel < -40 and facing > 0 then
						faceTo(-1)
					end
				elseif facing < 0 and lastClimb <= 0.07 then
					faceTo(1)
				end
				local ease = 1 - math.exp(-math.clamp(dt, 0, 1 / 15) * 6)
				-- The generic climb lean (-tilt) would pitch the left side flat, so it is cancelled while weaving and
				-- both sides share the same upward angle.
				weave += ((if weaving then 1 else 0) - weave) * ease
				aim += ((if weaving then -facing * 20 else 0) - aim) * ease
				body.Rotation += aim + tilt * weave
				body:SetAttribute("Facing", facing)
				body:SetAttribute("Pitch", aim)
			end
			-- The Phoenix climbs nose-up in place of the generic lean: 12 degrees on a slow climb, 15 on a full one (the
			-- Shop's CLIMB), riding the shared 4 degree sway. In a run (the Shop never calls drift) it banks up to 15
			-- degrees into its S-curve instead, passing through upright as the drift turns.
			if profileMascot == "Phoenix" then
				local drifting = previewClimb == nil and lastClimb > 0.07 and os.clock() - driftAt < 0.5
				local target = if drifting then math.clamp(driftVel / 320, -1, 1) else 0
				phoenixBank += (target - phoenixBank) * (1 - math.exp(-math.clamp(dt, 0, 1 / 15) * 5))
				local eased = tilt / 9 -- tilt eases toward 9 x lastClimb, which runs 0.45-1 while climbing
				local pitch = (12 + 3 * math.clamp((eased - 0.45) / 0.55, 0, 1))
					* math.clamp(eased / 0.45, 0, 1)
				body.Rotation += tilt - pitch * (1 - math.abs(phoenixBank)) + 15 * phoenixBank
			end
			MascotSpectacle.poseBody(parent)
			local remaining = spectacle.remainingParticleBudget()
			local launching = launchAt > popAt
			local age = time - math.max(launchAt, popAt)
			local shown = if bundle
					and not crowned
					and (launching or not ownPop)
					and age < 0.59
				then math.min(remaining, if launching then burstCount else #particles)
				else 0
			local spread = if launching then burstSize else 1
			for i, pixel in particles do
				pixel.Visible = i <= shown
				if pixel.Visible then
					-- Launch sprays down like exhaust (no expanding circle); a pop bursts all around.
					local angle = if launching
						then math.pi / 2 + (i / shown - 0.5) * 1.6
						else i * math.pi * 2 / shown
					local distance = (48 + i % 5 * 18) * age * spread
					pixel.Position = UDim2.fromOffset(
						burstX + math.cos(angle) * distance,
						burstY + math.sin(angle) * distance + age * age * 52
					)
					pixel.BackgroundTransparency = math.clamp(age / 0.59, 0, 1)
					pixel.Rotation = i * 20 + age * 120
				end
			end
			activeBurst = shown
			if entrance then
				pose(entrance)
			end
			if performer then
				performer(time)
			end
			emotes.draw(time)
			return remaining - shown
		end,
	}
end

return Mascot
