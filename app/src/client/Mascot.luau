--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local buildMascot = require(script.Parent.Mascots)
local MascotSpectacle = require(script.Parent.MascotSpectacle)
local Pixel = require(script.Parent.Mascots.Pixel)
local buildBalloons = require(script.Parent.Balloons)
local Art = require(script.Parent.World.Art)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local Kit = require(script.Parent.Spectacles.Kit)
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

function Mascot.create(parent: Instance)
	local root = Screen.frame(parent, { Name = "Mascot" })
	local displayScale: UIScale = Ui.make("UIScale", { Parent = root })
	local stage = Screen.frame(root, { Size = UDim2.fromOffset(1, 1), ZIndex = 3 })
	local stageScale: UIScale = Ui.make("UIScale", { Parent = stage })
	local body = Screen.frame(stage, { Name = "StageBody", Size = UDim2.fromOffset(1, 1), ZIndex = 3 })
	local starter = Config.Mascots[1].id
	local model, animate = buildMascot(body, starter)
	local bundle: typeof(buildBalloons(root))? = nil
	local profileSkin, profileMascot = "Sunrise", starter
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
		stage.Position = UDim2.fromOffset(baseOffsetX + appliedShift.X, appliedShift.Y)
	end
	local function layoutStage()
		local scale = baseStageScale * (if onHome then HOME_SCALE else 1)
		local offset = if onHome and homeArt then homeArtOffset(homeArt, scale) else Vector2.zero
		stageScale.Scale = scale
		baseOffsetX = offset.X
		stage.Position = UDim2.fromOffset(baseOffsetX + appliedShift.X, appliedShift.Y)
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
		-- Reserve the full balloon bundle and the optional three-object emote bubble.
		return 3 + (if bundle then 1 + Kit.guiCount(bundle.root) else 0)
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
				bundle = created
			end
		elseif bundle then
			bundle.destroy()
			bundle = nil
		end
	end

	style(profileMascot)
	local spectacle = MascotSpectacle.create(stage, profileMascot, accessoryCost())
	local count = Config.StartBalloons
	local activeBurst = 0
	local cheerUntil = -1
	-- Current emote: the equipped mascot performs it; the bubble hangs to the left of the mascot,
	-- level with its head, clear of the balloons above and the prompt card to the right.
	local emote: any = nil
	local emoteAt = -1
	local bubble: Frame? = nil
	local emoteScale: UIScale = Ui.make("UIScale", { Parent = body })
	local popAt = -1
	local launchAt = -1
	local elapsed = 0
	-- Glide from the current perch to the next stage position on both axes.
	local perchX, perchFrom, perchTarget, perchStart, perchSeconds = 0, 0, 0, 0, 0.28
	local perchY: number? = nil
	local perchFromY: number? = nil
	local perchTargetY: number? = nil
	local primePosition: Vector2? = nil
	local primeVelocity = Vector2.zero
	local primeFlightOrigin: Vector2? = nil
	local primeFlightCenterY = 0
	local primeStartedAt: number? = nil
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
	local function colors(skin: string, mascot: string)
		if skin ~= profileSkin then
			profileSkin = skin
			if bundle then
				bundle.skin(skin)
			end
		end
		if mascot ~= profileMascot then
			spectacle.destroy()
			model:Destroy()
			style(mascot)
			model, animate = buildMascot(body, mascot)
			facing = 1
			spectacle = MascotSpectacle.create(stage, mascot, accessoryCost())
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
		destroy = function()
			spectacle.destroy()
			root:Destroy()
		end,
		cancelFlight = function()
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
		emote = function(id: string)
			local def = Emotes.get(id)
			if not def then
				return
			end
			if bubble then
				bubble:Destroy()
			end
			emote, emoteAt = def, elapsed
			local shown = Emotes.bubble(root, def.text)
			shown.Position = UDim2.fromOffset(-30, -18)
			-- Undo the mascot's display scale so the text stays readable on short screens.
			Ui.make("UIScale", { Scale = 1 / math.max(displayScale.Scale, 0.25), Parent = shown })
			bubble = shown
		end,
		layout = function(scale: number, home: boolean?)
			onHome = home == true
			layoutStage()
			root.Visible = scale > 0
			displayScale.Scale = math.max(scale, 0.01)
			local counter = bubble and bubble:FindFirstChildOfClass("UIScale")
			if counter then
				counter.Scale = 1 / math.max(scale, 0.25)
			end
		end,
		showcaseBounds = function(_climbing: boolean, home: boolean?, _compact: boolean?): Rect
			local localScale = baseStageScale * (if home then HOME_SCALE else 1)
			local bounds = (if home then homeArt else SHOWCASE_ART[profileMascot])
				or Mascot.wideArtBounds(profileMascot)
				or (if profileMascot == "MoonFisher" then MOON_IDLE_ART else BODY_ART)
			local offset = if home and homeArt then homeArtOffset(homeArt, localScale) else Vector2.zero
			local min, max = bounds.Min * localScale + offset, bounds.Max * localScale + offset
			if bundle then
				min = Vector2.new(math.min(min.X, -70), math.min(min.Y, -115))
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
		position = function(): Vector2
			return Vector2.new(root.Position.X.Offset, root.Position.Y.Offset)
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
				if bundle then
					local last = bundle.position(poppedBalloon)
					burstX, burstY = last.X.Offset, last.Y.Offset
					paint(DEFAULT_BALLOONS)
				end
				Sounds.play("pop")
			elseif level > 0 and profileMascot ~= "NoillirkPrime" then
				if bundle then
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
			local emoteTime = time - emoteAt
			local emoting = emote ~= nil and emoteTime < emote.duration
			if bubble and (not emote or emoteTime > emote.duration + 0.4) then
				bubble:Destroy()
				bubble, emote = nil, nil
			end
			emoteScale.Scale = 1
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
			-- Lift tilt: the whole rig leans into the climb, harder on faster tiers.
			tilt += (lastClimb * 9 - tilt) * (1 - math.exp(-dt * 6))
			if prime then
				local target =
					Vector2.new(perchTarget + math.sin(time * 1.22) * 6, targetY + math.sin(time * 2.1) * 7)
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
					position = Vector2.new(origin.X * (1 - glide), startY + (targetY - startY) * glide)
					primeVelocity = Vector2.zero
				elseif primeFlightOrigin then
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
					perchX + driftX + math.sin(time * 1.22) * 6 + wobble,
					0,
					y + math.sin(time * 2.1) * 7
				)
				body.Rotation = math.sin(time * 1.45) * 4 + wobble - tilt
			end
			local state: Pixel.State = if pop < 0.43
				then "pop"
				elseif time < cheerUntil or emoting then "cheer"
				elseif lastClimb > 0.07 then "climb"
				else "idle"
			if not prime then
				animate(dt, state)
			end
			body.Position = UDim2.fromOffset(0, if prime then 0 else lastClimb * 5)
			if emoting then
				local dx, dy, rotation, scale = Emotes.pose(emote.motion, emoteTime, emote.duration)
				body.Position += UDim2.fromOffset(dx, dy)
				body.Rotation += rotation
				emoteScale.Scale = scale
			end
			if prime then
				-- Sample the root after it moves so this frame's head leads the body.
				if dt > 0 then
					animate(dt, state)
				end
			end
			if bundle then
				bundle.update(
					time,
					visibleBalloons,
					lastClimb,
					pop < 0.24 and refill,
					if pop < 0.24 then poppedBalloon else 0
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
			return remaining - shown
		end,
	}
end

return Mascot
