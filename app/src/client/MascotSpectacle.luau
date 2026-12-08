--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)
local Pixel = require(script.Parent.Mascots.Pixel)
local Spectacles = script.Parent.Spectacles
local Kit = require(Spectacles.Kit)

local MascotSpectacle = {}
type Flight = {
	cycles: () -> number,
	poseBody: () -> (),
	mascotId: string,
	body: Frame?,
	impact: (() -> Vector2)?,
}
local flights = setmetatable({} :: { [Instance]: Flight? }, { __mode = "k" })

function MascotSpectacle.cycles(parent: Instance, mascotId: string): number?
	local flight = flights[parent]
	return if flight and flight.mascotId == mascotId then flight.cycles() else nil
end

function MascotSpectacle.anchor(parent: Instance, mascotId: string): Vector2?
	local flight = flights[parent]
	local body = if flight and flight.mascotId == mascotId then flight.body else nil
	return if body then body.AbsolutePosition else nil
end

function MascotSpectacle.impactAnchor(parent: Instance, mascotId: string): Vector2?
	local flight = flights[parent]
	local impact = if flight and flight.mascotId == mascotId then flight.impact else nil
	return if impact then impact() else nil
end

function MascotSpectacle.poseBody(parent: Instance)
	local flight = flights[parent]
	if flight then
		flight.poseBody()
	end
end
export type Controller = {
	ownsSky: boolean,
	update: (dt: number, t: number, climbAlpha: number, age: number?) -> (),
	activeCount: () -> number,
	remainingParticleBudget: () -> number,
	destroy: () -> (),
}
type Builder = (Kit.Tools, Kit.Context) -> Kit.Recipe
local loadRecipe: (ModuleScript) -> Builder = require

local PREP_SECONDS = 0.15
function MascotSpectacle.timedCycles(age: number, frequency: number): number
	local time = math.max(0, age - PREP_SECONDS)
	local ramp = 0.18
	local eased = if time < ramp then time ^ 2 / (2 * ramp) else time - ramp / 2
	return eased * frequency
end

local STOP_SECONDS = 0.32
local SETTLE_SECONDS = 0.43
local ORIGIN = Vector2.new(230, 260)
local POWER: { [Kit.FlightState]: number } = {
	idle = 0,
	prep = 0,
	ascent = 1,
	sustain = 0.72,
	decel = 0.32,
	stop = 0.07,
	settle = 0,
}

local function ease(value: number, target: number, dt: number, speed: number): number
	return value + (target - value) * (1 - math.exp(-dt * speed))
end

-- A bounded canvas fades its fills, gradients and outlines together. Both recipe origins
-- coincide with the mascot's pivot, even when the whole showcase is scaled.
local function layer(root: Instance, name: string, z: number): (CanvasGroup, Frame)
	local canvas: CanvasGroup = Ui.make("CanvasGroup", {
		Name = name,
		Position = UDim2.fromOffset(-ORIGIN.X, -ORIGIN.Y),
		Size = UDim2.fromOffset(460, 410),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		GroupTransparency = 1,
		Interactable = false,
		Visible = false,
		ZIndex = z,
		Parent = root,
	})
	return canvas, Kit.group(canvas, ORIGIN.X, ORIGIN.Y)
end

local function fallback(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local color = Catalog.color(ctx.def.rarity)
	local wind = kit.group(ctx.back, -65, 18)
	wind.Rotation = -16
	local curl = kit.ribbon(wind, 0, 0, 125, 6, 3, color)
	local halo = kit.ring(ctx.back, 0, -3, 76, 63, color, 1.5, 0.45)
	return {
		step = function(_dt, clock, _alpha)
			curl(clock * 1.2)
			halo.Rotation = -14 + math.sin(clock * 0.9) * 5
		end,
	}
end

function MascotSpectacle.create(root: Instance, mascotId: string, accessoryCost: number): Controller
	local def = Catalog.mascot(mascotId)
	local rank = Catalog.rank(def.rarity)
	local build: Builder = fallback
	local module = Spectacles:FindFirstChild(def.id)
	if module and module:IsA("ModuleScript") then
		build = loadRecipe(module)
	end
	local backCanvas, back = layer(root, "SpectacleBack", 1)
	local frontCanvas, front = layer(root, "SpectacleFront", 5)
	local stageBody = root:FindFirstChild("StageBody")
	local body = if stageBody and stageBody:IsA("Frame") then stageBody else nil
	local ctx: Kit.Context = {
		back = back,
		front = front,
		body = body,
		def = def,
		rank = rank,
		trail = def.trail or { def.color, Color3.new(1, 1, 1) },
		reduceMotion = function()
			return Screen.reduceMotion
		end,
		state = "idle",
		phase = 0,
		power = 0,
		prep = 0,
		brake = 0,
	}
	local kit, updateParticles, remainingParticleBudget, finish, activeParticles = Kit.new(ctx)
	local recipe = build(kit, ctx)
	local idleVisibility = recipe.idleVisibility or 0
	local geometry = 2 + Kit.guiCount(backCanvas) + Kit.guiCount(frontCanvas)
	-- Some recipes mount geometry directly on the body (for example Albatross's wing wakes).
	local fixed = 2 + Kit.guiCount(root) + accessoryCost -- mascot root and stage, plus descendants
	local bodyCost = fixed - geometry
	-- Launch effects (afterimages, cloud kick) are only visible during the dash and have their own allowance.
	local launchCost = 0
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node:GetAttribute("LaunchFx") then
			launchCost += 1 + Kit.guiCount(node)
		end
	end
	assert(launchCost <= Kit.launchLimit, def.id .. " exceeds the launch effect budget")
	assert(fixed - launchCost <= Kit.mascotLimit, def.id .. " exceeds the mascot GUI budget")
	finish(Kit.mascotLimit - (fixed - launchCost))
	local frequency = math.clamp(recipe.frequency or 1.1, 0.1, 10)
	local ascentSeconds = math.clamp(0.5 / frequency + 0.08, 0.26, 0.65)
	local clock, stateTime, previousAlpha, rate, visibility = 0, 0, 0, 0, 0
	local cadence, cycles = 0, 0
	local launchClock: number? = nil -- Shop preview: seconds since prep handed over to ascent
	local hover = def.flight == "hovering" or def.id == "CometGecko"
	local bodyPose: Pixel.FlightPose = { lift = 0, prep = 0, brake = 0, bob = 0, phase = 0, power = 0 }
	local particleStep = 0
	local particlesEnabled = false
	local particleAge: number? = nil
	local previousParticleAge: number? = nil
	local staticClimbing: boolean? = nil
	local destroyed = false
	local pivot = root.Parent
	local container = pivot and pivot.Parent
	local impact = recipe.impactAnchor
	local flight: Flight = {
		mascotId = def.id,
		body = body,
		impact = if impact
			then function()
				return front.AbsolutePosition + impact() * front.AbsoluteSize.X
			end
			else nil,
		cycles = function()
			return cycles
		end,
		poseBody = function()
			local bodyMotion = recipe.bodyMotion
			local still = Screen.reduceMotion
			local poseAlpha = if still
				then (if staticClimbing == true and visibility > 0.003 then 1 else 0)
				else visibility
			if poseAlpha > 0.003 then
				if body and bodyMotion then
					local roll, y = bodyMotion(if still then 0 else clock, if still then 0 else ctx.phase)
					body.Rotation += (roll - body.Rotation) * poseAlpha
					body.Position += UDim2.fromOffset(0, y * poseAlpha)
				end
				if recipe.afterBody then
					recipe.afterBody(ctx.phase, poseAlpha)
				end
			end
			local age = particleAge
			if particlesEnabled and age and age - (previousParticleAge or 0) > 0.1 then
				-- Refill the live particle window when a reveal arrives partway through an ascent.
				local phase = ctx.phase
				updateParticles(0, clock, false)
				local cursor = math.max(PREP_SECONDS, age - 1.2)
				while cursor < age do
					local step = math.min(0.05, age - cursor)
					cursor += step
					ctx.phase = MascotSpectacle.timedCycles(cursor, frequency) % 1
					updateParticles(step, cursor, true)
				end
				ctx.phase = phase
			else
				updateParticles(particleStep, clock, particlesEnabled)
			end
			previousParticleAge = if particlesEnabled then age else nil
		end,
	}
	if container then
		flights[container] = flight
	end

	local function nextState(state: Kit.FlightState, alpha: number): Kit.FlightState
		local regainingLift = rate > 0.16 and alpha > 0.035
		if state == "idle" then
			return if alpha > 0.02 then "prep" else "idle"
		elseif state == "prep" then
			if rate < -0.12 and alpha < 0.04 then
				return "settle"
			end
			return if stateTime >= PREP_SECONDS then "ascent" else "prep"
		elseif state == "ascent" or state == "sustain" then
			if rate < -0.10 or alpha < 0.02 then
				return "decel"
			end
			return if state == "sustain" or (stateTime >= ascentSeconds and rate < 0.9)
				then "sustain"
				else "ascent"
		elseif state == "decel" then
			if regainingLift then
				return "ascent"
			elseif alpha < 0.24 and stateTime >= 0.14 then
				return "stop"
			end
			return if stateTime > 0.20 and rate > -0.06 then "sustain" else "decel"
		elseif state == "stop" then
			if regainingLift then
				return "ascent"
			end
			return if stateTime >= STOP_SECONDS then "settle" else "stop"
		end
		if regainingLift then
			return "ascent"
		end
		return if stateTime >= SETTLE_SECONDS then "idle" else "settle"
	end

	local function show(amount: number)
		local visible = amount > 0.003
		backCanvas.Visible, frontCanvas.Visible = visible, visible
		backCanvas.GroupTransparency, frontCanvas.GroupTransparency = 1 - amount, 1 - amount
		if recipe.visibility then
			recipe.visibility(visible)
		end
	end

	return {
		ownsSky = rank >= 4,
		remainingParticleBudget = remainingParticleBudget,
		activeCount = function()
			return if backCanvas.Visible then fixed + activeParticles() else bodyCost
		end,
		update = function(dt, _t, climbAlpha, age)
			if destroyed then
				return
			end
			local alpha = math.clamp(climbAlpha, 0, 1)
			particlesEnabled, particleAge = false, age
			ctx.timed = age ~= nil
			if ctx.reduceMotion() then
				ctx.launch, launchClock, bodyPose.launch = nil, nil, nil
				show(if idleVisibility > 0 then idleVisibility else alpha)
				back.Position, front.Position =
					UDim2.fromOffset(ORIGIN.X, ORIGIN.Y), UDim2.fromOffset(ORIGIN.X, ORIGIN.Y)
				local climbing = alpha > 0.003
				if not climbing and idleVisibility == 0 then
					staticClimbing = nil
				elseif staticClimbing ~= climbing then
					ctx.state = "sustain"
					ctx.phase, ctx.power, ctx.prep, ctx.brake = 0.25, 0, 0, 0
					local staticAlpha = if idleVisibility > 0 then (if climbing then 1 else 0) else alpha
					if recipe.rest then
						recipe.rest(staticAlpha)
					else
						recipe.step(0, 0, staticAlpha)
					end
					staticClimbing = climbing
				end
				Pixel.setFlight(root, nil)
				updateParticles(0, clock, false)
				previousAlpha, visibility, rate = alpha, alpha, 0
				stateTime, bodyPose.bob = 0, 0
				if alpha <= 0.003 then
					ctx.state = "idle"
					ctx.phase, ctx.power, ctx.prep, ctx.brake, cadence, cycles = 0, 0, 0, 0, 0, 0
				end
				return
			end
			staticClimbing = nil
			local step = math.clamp(dt, 0, 1 / 15)
			if step > 0 then
				rate = ease(rate, (alpha - previousAlpha) / math.max(dt, step), step, 18)
			end
			previousAlpha = alpha
			stateTime += step
			local state: Kit.FlightState = if not age
				then nextState(ctx.state, alpha)
				elseif alpha <= 0.003 then "idle"
				elseif age < PREP_SECONDS then "prep"
				elseif age > 0.38 and alpha < 1 then "decel"
				elseif age < PREP_SECONDS + ascentSeconds then "ascent"
				else "sustain"
			if state ~= ctx.state then
				if ctx.state == "prep" and state == "ascent" then
					launchClock = 0
				end
				stateTime = 0
				ctx.state = state
			end
			if state == "idle" or state == "prep" then
				launchClock = nil
			elseif launchClock then
				launchClock += step
			end
			ctx.launch = if state == "idle"
				then nil
				elseif age then (if age >= PREP_SECONDS then age - PREP_SECONDS else nil)
				else launchClock
			bodyPose.launch = ctx.launch
			if state == "idle" then
				ctx.phase, ctx.prep, ctx.brake, ctx.power, visibility = 0, 0, 0, 0, 0
				bodyPose.lift, bodyPose.prep, bodyPose.brake, bodyPose.bob = 0, 0, 0, 0
				bodyPose.phase, bodyPose.power = 0, 0
				cadence, cycles = 0, 0
				show(idleVisibility)
				if idleVisibility > 0 then
					back.Position, front.Position =
						UDim2.fromOffset(ORIGIN.X, ORIGIN.Y), UDim2.fromOffset(ORIGIN.X, ORIGIN.Y)
					recipe.step(step, clock, 0)
				end
				Pixel.setFlight(root, bodyPose)
				updateParticles(0, clock, false)
				return
			end
			local targetVisibility = if age
				then alpha
				elseif state == "prep" then math.max(alpha * 0.55, 0.08)
				elseif state == "decel" or state == "stop" then math.max(alpha, 0.56)
				elseif state == "settle" then 0
				else alpha
			visibility = ease(visibility, targetVisibility, step, if state == "settle" then 13 else 14)
			ctx.power = ease(ctx.power, POWER[state], step, 9)
			ctx.prep = ease(ctx.prep, if state == "prep" then 1 else 0, step, 19)
			ctx.brake =
				ease(ctx.brake, if state == "stop" then 1 else 0, step, if state == "stop" then 15 else 10)
			if age then
				clock = age
				cycles = MascotSpectacle.timedCycles(age, frequency)
				if age - (previousParticleAge or 0) > 0.1 then
					visibility = alpha
					ctx.power = POWER[state]
				end
			elseif state ~= "prep" then
				local targetCadence = if state == "sustain" and recipe.fullSpeed
					then 1
					else 0.23 + ctx.power * 0.77
				cadence = if recipe.fullSpeed then ease(cadence, targetCadence, step, 12) else targetCadence
				if math.abs(cadence - targetCadence) < 0.005 then
					cadence = targetCadence
				end
				cycles += step * frequency * cadence
			end
			ctx.phase = cycles % 1
			local targetBob = if hover and (state == "stop" or state == "settle")
				then math.sin((stateTime + (if state == "settle" then STOP_SECONDS else 0)) * 19) * ctx.brake * -9
				else 0
			local bob = ease(bodyPose.bob, targetBob, step, 24)
			bodyPose.lift, bodyPose.prep, bodyPose.brake, bodyPose.bob = visibility, ctx.prep, ctx.brake, bob
			bodyPose.phase, bodyPose.power = ctx.phase, ctx.power
			Pixel.setFlight(root, bodyPose)
			local position = UDim2.fromOffset(ORIGIN.X, ORIGIN.Y + bob)
			back.Position, front.Position = position, position
			show(idleVisibility + (1 - idleVisibility) * visibility)
			if not age then
				clock += step
			end
			recipe.step(step, clock, alpha)
			particleStep, particlesEnabled = step, true
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			if container and flights[container] == flight then
				flights[container] = nil
			end
			Pixel.setFlight(root, nil)
			ctx.launch, launchClock = nil, nil
			updateParticles(0, clock, false)
			show(0)
			backCanvas:Destroy()
			frontCanvas:Destroy()
		end,
	}
end

return MascotSpectacle
