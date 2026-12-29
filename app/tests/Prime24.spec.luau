--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			if key == "FindFirstChild" then
				return function(_, name: string)
					local child = path .. "/" .. name
					return if fs.isFile(child .. ".luau") then node(child) else nil
				end
			elseif key == "IsA" then
				return function(_, class: string)
					return class == "ModuleScript"
				end
			end
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end

local clock = 10
local cues: { string } = {}
local modules: { [string]: any } = {
	["src/client/Sounds"] = {
		play = function(name: string)
			table.insert(cues, name)
		end,
	},
}
local function load(module: any): any
	local path = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script, env.require = module, load
		env.game = {
			GetService = function()
				return {
					Shared = node("src/shared"),
					WaitForChild = function()
						return node("src/shared")
					end,
				}
			end,
		}
		if path == "src/client/Mascot" then
			env.os = table.clone(os)
			env.os.clock = function()
				return clock
			end
		end
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Pixel = load(node("src/client/Mascots/Pixel"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Mascot = load(node("src/client/Mascot"))
local build = load(node("src/client/Mascots/NoillirkPrime"))
local dt = 1 / 60

local function rig()
	local stage = roblox.Instance.new("Frame")
	local body = roblox.Instance.new("Frame")
	body.Parent = stage
	local model, animate = build(body)
	local flight = { phase = 0, power = 1, lift = 0, prep = 0, brake = 0, bob = 0, launch = nil :: number? }
	Pixel.setFlight(stage, flight)
	return stage, model, animate, flight
end

-- Studio refuses a gradient with more than twenty keys, which lune does not. A strip that shows something must also keep
-- its place and size from one paint to the next, since the engine can draw its new colours a frame late.
local function watchBody(model: Frame): () -> ()
	local art = model:FindFirstChild("BodyArt") :: Frame
	local last: { [Frame]: { shown: boolean, position: any, size: any } } = {}
	return function()
		for _, strip in art:GetChildren() do
			local gradient = strip:FindFirstChildOfClass("UIGradient") :: UIGradient
			local colors, opacity = gradient.Color.Keypoints, gradient.Transparency.Keypoints
			assert(#colors <= 20 and #opacity <= 20, "A body strip fits the gradient's twenty keys")
			local shown = #opacity > 2 or opacity[1].Value == 0
			local before = last[strip :: Frame]
			if before then
				assert(before.size == (strip :: Frame).Size, "A body strip never resizes")
				assert(
					not before.shown or before.position == (strip :: Frame).Position,
					"A resting body strip clears before it moves"
				)
			end
			last[strip :: Frame] =
				{ shown = shown, position = (strip :: Frame).Position, size = (strip :: Frame).Size }
		end
	end
end
do
	local stage, model, animate = rig()
	Pixel.setFlight(stage, nil)
	local check = watchBody(model)
	check()
	for _ = 1, 240 do
		animate(1 / 30, "idle")
		check()
	end
	stage:Destroy()
end

local stage, model, animate, flight = rig()
local controlStage, control, animateControl, controlFlight = rig()
local parts, controlParts = model:GetDescendants(), control:GetDescendants()
assert(#parts == #controlParts, "Both poses share the same rig geometry")
for _, part in parts do
	local name = string.lower(part.Name)
	assert(name ~= "launchfx" and not name:find("puff") and not name:find("ghost"), "No launch geometry")
	assert(not part:GetAttribute("LaunchFx"), "No launch effects marked on any descendant")
end
local function samePose(part: Frame, reference: Frame)
	assert(part.Name == reference.Name and part.Size == reference.Size, "Launch and prep add no stretch")
	assert(part.AnchorPoint == reference.AnchorPoint, "Launch and prep preserve the pivot")
	assert(part.Position == reference.Position, "Launch and prep add no positional kick")
	assert(part.Rotation == reference.Rotation, "Launch and prep add no rotation")
end
for frame = 1, 90 do
	local age = frame * dt
	flight.lift = math.clamp(math.min(age / 0.18, (1.5 - age) / 0.38), 0, 1)
	controlFlight.lift = flight.lift
	model:SetAttribute("PrimeProgress", age / 1.5)
	control:SetAttribute("PrimeProgress", age / 1.5)
	model:SetAttribute("PrimeLift", flight.lift)
	control:SetAttribute("PrimeLift", controlFlight.lift)
	flight.prep = if frame % 2 == 0 then 1 else 0
	flight.launch = if frame % 3 == 0 then 0.1 else nil
	flight.brake = if frame % 5 == 0 then 1 else 0
	animate(dt, if frame % 7 == 0 then "pop" else "climb")
	animateControl(dt, "climb")
	samePose(model, control)
	assert(model.Rotation == 0 and math.abs(model.Position.Y.Offset) <= 3, "The rig holds a slow hover bob")
	for i, part in parts do
		if part:IsA("Frame") then
			samePose(part, controlParts[i] :: Frame)
		end
	end
end
assert(#model:GetDescendants() == #parts, "The climb creates no effects in the rig")
stage:Destroy()
controlStage:Destroy()

local host = roblox.Instance.new("Frame")
local mascot = Mascot.create(host)
mascot.colors("Sunrise", "NoillirkPrime")
local root = host:FindFirstChild("Mascot") :: Frame
local gameplayStage = root:FindFirstChildWhichIsA("Frame") :: Frame
local body = gameplayStage:FindFirstChild("StageBody") :: Frame
local prime = body:FindFirstChildWhichIsA("Frame") :: Frame
local headArt = body:FindFirstChild("HeadArt", true) :: Frame
local reference = roblox.Instance.new("Frame")
local head = Kit.bodyAnchor(nil, headArt, reference, Vector2.one)
local idleStage, idle, animateIdle = rig()
local idleBody = idle.Parent :: Frame
local idleFluke = Kit.bodyAnchor(idleBody, "Fluke", reference)
local gameplayFluke = Kit.bodyAnchor(body, "Fluke", reference)
mascot.perch(-90, 0, 230)
mascot.update(0, dt, 0, 275)
animateIdle(dt, "idle")
assert(mascot.position() == Vector2.new(-90, 230), "Initial layout places the mascot at its perch")

local function glideTo(x: number, y: number?, seconds: number)
	local target = Vector2.new(x, y or 275)
	local start = mascot.position()
	local direction = (target - start).Unit
	local previous, velocity = start, Vector2.zero
	mascot.perch(x, seconds, y)
	for frame = 1, 90 do
		-- Hold the hover phase fixed to measure the response to a stationary target.
		mascot.update(0, dt, 0, 275)
		animateIdle(dt, "idle")
		local position = mascot.position()
		local nextVelocity = (position - previous) / dt
		assert(
			(position - target):Dot(direction) <= 1,
			"The spring does not overshoot by more than one pixel"
		)
		assert((nextVelocity - velocity).Magnitude <= 3 / dt, "Velocity changes continuously")
		if frame == 1 then
			assert((position - start).Magnitude <= 2, "The first glide frame eases out of the previous perch")
		end
		previous, velocity = position, nextVelocity
	end
	assert((mascot.position() - target).Magnitude <= 1, "The spring settles on the new target")
end

glideTo(0, 275, 0.28)
glideTo(-90, 230, 0.4)
glideTo(0, nil, 0.28)

mascot.setCount(3, false, 4)
local duration = 4
local peakBank, lastBank = 0, 0
local previousDirection, turns, checked = 0, 0, 0
local previousHeadX = head().X
for frame = 1, math.round((duration + 1.6) / dt) do
	local age = frame * dt
	clock += dt
	local u = math.min(age / duration, 1)
	local drift = if u < 1 then -math.sin(u * math.pi * 2.5) * 180 * math.sin(math.pi * u) ^ 0.8 else 0
	mascot.drift(drift)
	local alpha = math.clamp(math.min(age / 0.18, (duration - age) / 0.38), 0, 1)
	mascot.update(0, dt, age, 275, nil, if age < duration then age else nil, alpha, duration)
	animateIdle(dt, "idle")
	local bank = prime:GetAttribute("PrimeBank") :: number
	assert(math.abs(bank - lastBank) <= 2.5001, "Bank changes by at most 2.5 degrees per frame")
	peakBank = math.max(peakBank, math.abs(bank))
	lastBank = bank
	local headX = head().X
	local velocity = (headX - previousHeadX) / dt
	previousHeadX = headX
	if age <= duration - 0.38 and math.abs(velocity) > 60 then
		local direction = math.sign(velocity)
		if direction ~= previousDirection then
			turns += 1
			previousDirection = direction
		end
		assert(
			bank * velocity > 0,
			string.format(
				"Bank follows lateral motion at %.2fs (%.2f degrees, %.1f px/s)",
				age,
				bank,
				velocity
			)
		)
		checked += 1
	end
end
assert(#cues == 0, "A high-tier climb and touchdown play no sound")
assert(peakBank >= 16 and peakBank <= 22, "Peak bank is between 16 and 22 degrees")
assert(turns >= 3 and checked >= 60, "Both directions and multiple drift reversals exercise the bank")

assert((gameplayFluke() - idleFluke()).Magnitude <= 1, "Touchdown recoils to the idle coil")
mascot.setCount(2, true, 0)
assert(#cues == 1 and cues[1] == "balloon_pop", "A failed answer still plays the pop")
idleStage:Destroy()
mascot.destroy()
host:Destroy()

local spinStage, spinModel, animateSpin, spinFlight = rig()
local spinBody = spinModel.Parent :: Frame
local torso = spinModel:FindFirstChild("Spine2") :: Frame
local fluke = Kit.bodyAnchor(nil, spinModel:FindFirstChild("Fluke", true) :: Frame, reference)
spinFlight.lift = 1
for _ = 1, 30 do
	animateSpin(dt, "climb")
end
spinFlight.lift = 0.35
for _ = 1, 17 do
	animateSpin(dt, "climb")
end
-- The end of a full spin: the turn jumps from almost all the way round back to none.
local before, after = 354, 0
spinBody.Rotation = before
animateSpin(dt, "climb")
local torsoBefore, flukeBefore = torso.Rotation, fluke()
spinBody.Rotation = after
animateSpin(dt, "climb")
assert(
	math.abs(torso.Rotation - torsoBefore) <= 12 and (fluke() - flukeBefore).Magnitude <= 30,
	"A full Wow spin keeps the recoiling torso and fluke continuous"
)
spinStage:Destroy()

local shop = roblox.Instance.new("Frame")
local preview = Mascot.create(shop)
preview.colors("Sunrise", "NoillirkPrime")
local back = shop:FindFirstChild("SpectacleBack", true) :: CanvasGroup
local function visibleStardust(): number
	local count = 0
	for _, part in back:GetDescendants() do
		if part:IsA("Frame") and part.Name == "PrimeStardust" and part.Visible then
			count += 1
		end
	end
	return count
end

preview.perch(20, 0)
preview.update(0, dt, 0, 230)
local initial = preview.position()
for _ = 1, 90 do
	preview.perch(20, 0)
	local previous = preview.position()
	preview.update(0, dt, 0, 275)
	assert((preview.position() - previous).Magnitude <= 3, "Repeated Shop perch calls preserve the spring")
end
assert(
	initial == Vector2.new(20, 230) and (preview.position() - Vector2.new(20, 275)).Magnitude <= 1,
	"The Shop spring settles at the updated stage center"
)

local previousDust = visibleStardust()
assert(previousDust == 0, "The wake starts empty")
for frame = 0, 20 do
	local age = 1.2 + frame * dt
	preview.update(0, dt, age, 275, nil, age, 1, duration)
	local visible = visibleStardust()
	assert(visible <= previousDust + 1, "A late ascent reveal adds at most one stardust particle per frame")
	previousDust = visible
end
assert(previousDust >= 4, "Stardust builds into a visible wake after the late reveal")
preview.destroy()
shop:Destroy()
reference:Destroy()

print("Prime launch-free rig, silent climb, smooth bank, critically damped glide and idle recoil passed")
