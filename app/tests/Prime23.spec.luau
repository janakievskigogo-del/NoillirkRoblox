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

local fakeClock = 10
local modules: { [string]: any } = {
	["src/client/Sounds"] = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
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
				return fakeClock
			end
		end
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Kit = load(node("src/client/Spectacles/Kit"))
local Pixel = load(node("src/client/Mascots/Pixel"))
local build = load(node("src/client/Mascots/NoillirkPrime"))
local reference = roblox.Instance.new("Frame")
local rest = {
	Vector2.new(0, -42),
	Vector2.new(-15, -36),
	Vector2.new(-30, -24),
	Vector2.new(-33, -6),
	Vector2.new(-15, 6),
	Vector2.new(9, 6),
	Vector2.new(30, 15),
	Vector2.new(33, 30),
	Vector2.new(15, 42),
	Vector2.new(-9, 45),
	Vector2.new(-33, 42),
}
local dt, frames = 1 / 120, 168
local tau = 2 * math.pi
local omega = tau / (frames * dt)
local stageScale, bodyScale = 1.6, 1.1

local function rotate(point: Vector2, angle: number): Vector2
	local c, s = math.cos(angle), math.sin(angle)
	return Vector2.new(c * point.X - s * point.Y, s * point.X + c * point.Y)
end

local function rig(lift: number)
	local stage = roblox.Instance.new("Frame")
	stage.Rotation = -8
	local body = roblox.Instance.new("Frame")
	body.Rotation = 5
	body.Parent = stage
	for _, spec in { { frame = stage, scale = stageScale }, { frame = body, scale = bodyScale } } do
		local zoom = roblox.Instance.new("UIScale")
		zoom.Scale = spec.scale
		zoom.Parent = spec.frame
	end
	local model, animate = build(body)
	local flight = { phase = 0, power = 1, lift = lift, prep = 0, brake = 0, bob = 0 }
	Pixel.setFlight(stage, flight)
	model:SetAttribute("PrimeProgress", lift)
	local headFrame = model:FindFirstChild("Head") :: Frame
	local links = {}
	local joints = {}
	local torsoJoints = {}
	for i = 1, #rest - 1 do
		local layer = model:FindFirstChild("Spine" .. i) :: Frame
		local topLeft = Vector2.new(layer.Position.X.Offset, layer.Position.Y.Offset) - Vector2.one
		local start = Kit.bodyAnchor(layer, layer, reference, rest[i] - topLeft)
		local finish = Kit.bodyAnchor(layer, layer, reference, rest[i + 1] - topLeft)
		links[i] = { layer = layer, start = start, finish = finish }
		joints[i] = start
		if i == 2 or i == 3 then
			torsoJoints[i] = Kit.bodyAnchor(headFrame, layer, reference, rest[i] - topLeft)
		end
	end
	joints[#rest] = links[#links].finish
	local headArt = model:FindFirstChild("HeadArt", true) :: Frame
	local head = Kit.bodyAnchor(nil, headArt, reference, Vector2.one)
	local headTop = Kit.bodyAnchor(nil, headArt, reference, Vector2.new(1, -19))
	local localHead = Kit.bodyAnchor(headFrame, headArt, reference, Vector2.one)
	return {
		stage = stage,
		model = model,
		animate = animate,
		flight = flight,
		joints = joints,
		links = links,
		headBank = function(): number
			local up = headTop() - head()
			return math.deg(math.atan2(up.X, -up.Y))
		end,
		headX = function(climb: number): number
			-- Undo the bank around the torso to recover the rendered head's lateral swim offset.
			local torso = (torsoJoints[2]() + torsoJoints[3]()) * 0.5
			local parentAngle = math.rad(stage.Rotation + body.Rotation + model.Rotation)
			local bank = math.rad(model:GetAttribute("PrimeBank") :: number)
			return (torso + rotate(localHead() - torso, parentAngle * climb - bank)).X
		end,
		parentRotation = function(): number
			return stage.Rotation + body.Rotation + model.Rotation
		end,
	}
end

local moving, neutral, drifting, idle = rig(1), rig(1), rig(1), rig(0)
local lateral = {}
for i = 1, #rest do
	lateral[i] = {}
end
local drift = 100
local driftTurns, lowBankFrames, peakBank = 0, 0, 0
drifting.model:SetAttribute("PrimeDriftVel", drift)
local function assertLinks()
	for i, link in moving.links do
		local start, finish = link.start(), link.finish()
		assert(math.abs((finish - start).Magnitude - (rest[i + 1] - rest[i]).Magnitude) <= 1, "Rest length")
		assert((finish - moving.joints[i + 1]()).Magnitude <= 1, "Link endpoints meet at the joint")
	end
end

local warmup = 240
local previousHeadX = moving.headX(0)
local function assertHeadTravel(climb: number)
	local headX = moving.headX(climb)
	local travel = headX - previousHeadX
	local bank = moving.model:GetAttribute("PrimeBank") :: number
	if climb == 1 and math.abs(travel) > 0.55 then
		assert(bank * travel > 0, "Bank follows head travel outside the turnaround")
	end
	previousHeadX = headX
end

local driftDecay = math.exp(-dt / 0.12)
local previousOpposingDrift = 0
for frame = 1, warmup + frames do
	local phase = frame * dt * omega
	local velocity = 20 * omega * math.cos(phase) * stageScale * bodyScale
	-- Drive the drift filter so its output cancels the analytic swim velocity.
	neutral.model:SetAttribute(
		"PrimeDriftVel",
		(-velocity - driftDecay * previousOpposingDrift) / (1 - driftDecay)
	)
	previousOpposingDrift = -velocity
	moving.animate(dt, "climb")
	neutral.animate(dt, "climb")
	drifting.animate(dt, "climb")
	idle.animate(dt, "idle")
	assertLinks()
	assertHeadTravel(moving.model:GetAttribute("PrimeExtension") :: number)
	if frame > warmup then
		local bank = moving.model:GetAttribute("PrimeBank") :: number
		local headBank = moving.headBank()
		local torsoBank = 0
		for i = 1, 3 do
			-- Remove the wave's local tangent and the art's rest orientation with the same pose at zero bank.
			local world = moving.links[i].layer.Rotation + moving.parentRotation()
			local unbanked = neutral.links[i].layer.Rotation + neutral.parentRotation()
			torsoBank += (world - unbanked) / 3
		end
		assert(
			math.abs(neutral.model:GetAttribute("PrimeBank") :: number) < 0.01,
			"Opposing velocities cancel"
		)
		assert(math.abs(headBank - bank) < 0.01, "HeadArt renders the published bank")
		assert(math.abs(torsoBank - bank) < 0.01, "Spine1 through Spine3 carry the published bank")
		if math.abs(math.cos(phase)) > 0.5 then
			assert(
				headBank * velocity > 0 and torsoBank * velocity > 0,
				"Head and torso bank with lateral travel"
			)
		end
		peakBank = math.max(peakBank, math.abs(bank))
		if math.abs(bank) < 12 then
			lowBankFrames += 1
		end
		if frame % (frames / 2) == frames / 4 then
			driftTurns += 1
			assert(
				drifting.headBank() > 0,
				"Positive gameplay drift banks the head at an internal turnaround"
			)
		end
		local pivot = (moving.joints[2]() + moving.joints[3]()) * 0.5
		local neutralPivot = (neutral.joints[2]() + neutral.joints[3]()) * 0.5
		local bankRadians = math.rad(bank)
		for i, joint in moving.joints do
			assert(
				(joint() - pivot - rotate(neutral.joints[i]() - neutralPivot, bankRadians)).Magnitude < 0.01,
				"Every joint rotates around the same upper torso pivot"
			)
			local point = pivot + rotate(joint() - pivot, math.rad(moving.parentRotation()) - bankRadians)
			lateral[i][frame - warmup] = point.X
		end
	end
end
assert(peakBank >= 16 and peakBank <= 22, "Head and torso peak within the bank range")
assert(driftTurns == 2, "Both internal turnarounds were sampled with gameplay drift")
assert(lowBankFrames >= frames / 4, "Bank stays below 12 degrees for at least a quarter stroke")

-- Fit one temporal sine to each joint, then unwrap the measured phase from head to fluke.
local previousPhase, totalLag = 0, 0
local amplitudes = {}
for i, samples in lateral do
	local mean, sine, cosine = 0, 0, 0
	for frame, x in samples do
		local phase = (frame + warmup) * dt * omega
		mean += x / frames
		sine += 2 * x * math.sin(phase) / frames
		cosine += 2 * x * math.cos(phase) / frames
	end
	for frame, x in samples do
		local phase = (frame + warmup) * dt * omega
		assert(
			math.abs(x - mean - sine * math.sin(phase) - cosine * math.cos(phase)) < 0.05,
			"One sine per joint"
		)
	end
	amplitudes[i] = math.sqrt(sine ^ 2 + cosine ^ 2)
	local phase = math.atan2(-cosine, sine)
	if i > 1 then
		local lag = (phase - previousPhase) % tau
		assert(lag > 0.01 and lag < math.pi, "Stroke crests travel in order from head to fluke")
		totalLag += lag
	end
	previousPhase = phase
end
assert(amplitudes[2] >= 15 and amplitudes[2] / amplitudes[#rest] >= 0.6, "Neck and fluke both swim")
assert(totalLag >= 0.8 * tau and totalLag <= 1.2 * tau, "The spine spans about one wavelength")

moving.flight.lift = 0.21
moving.model:SetAttribute("PrimeLift", 1)
moving.animate(dt, "climb")
idle.animate(dt, "idle")
moving.flight.lift = 0
moving.model:SetAttribute("PrimeLift", 0)
moving.model:SetAttribute("PrimeProgress", 0)
for _ = 1, warmup do
	moving.animate(dt, "idle")
	idle.animate(dt, "idle")
	assertLinks()
	assert(moving.model.Rotation == 0, "Touchdown keeps the rig upright")
	assert(moving.model.Position == idle.model.Position, "Touchdown keeps the gentle hover bob")
end
assert(moving.model:GetAttribute("PrimeBank") == 0, "Landing fades the bank to zero")
for i, joint in moving.joints do
	assert((joint() - idle.joints[i]()).Magnitude <= 1, "Each joint returns to the idle coil")
end
for _, sample in { moving, neutral, drifting, idle } do
	sample.stage:Destroy()
end
reference:Destroy()

local host = roblox.Instance.new("Frame")
local mascot = load(node("src/client/Mascot")).create(host)
local Screen = load(node("src/client/Screen"))
mascot.colors("Sunrise", "NoillirkPrime")
local root = host:FindFirstChild("Mascot") :: Frame
local stage = root:FindFirstChildWhichIsA("Frame") :: Frame
local body = stage:FindFirstChild("StageBody") :: Frame
local model = body:FindFirstChildWhichIsA("Frame") :: Frame
local duration = 4
for frame = 1, 240 do
	local age = frame * dt
	fakeClock += dt
	mascot.drift(drift * age)
	mascot.update(0, dt, age, 260, nil, age, 1, duration)
	if age > 1 then
		assert(
			math.abs((model:GetAttribute("PrimeDriftVel") :: number) - drift) < 10,
			"Gameplay publishes the rendered sweep velocity"
		)
		assert(body.Rotation == 0, "Prime banks without generic body tilt")
	end
end
for _, part in root:GetDescendants() do
	if part:IsA("Frame") then
		local name = string.lower(part.Name)
		assert(not name:find("astrolabe") and not name:find("ring"), "The live round has no Prime ring")
	end
end
fakeClock += dt
mascot.drift(drift * (2 - dt))
mascot.update(0, dt, 2 + dt, 260, nil, 2 + dt, 1, duration)
assert(model:GetAttribute("PrimeDriftVel") > 0, "A reversal carries the rendered momentum")
for frame = 2, 100 do
	local age = 2 + frame * dt
	fakeClock += dt
	mascot.drift(drift * (4 - age))
	mascot.update(0, dt, age, 260, nil, age, 1, duration)
end
assert(model:GetAttribute("PrimeDriftVel") < -80, "Rendered drift follows the sustained reversal")
local settledAge = 2 + 100 * dt
fakeClock += dt
mascot.update(0, dt, settledAge + dt, 260, true)
assert(model:GetAttribute("PrimeDriftVel") == 0, "Shop preview has no drift")
fakeClock += 0.51
mascot.update(0, dt, settledAge + 2 * dt, 260, nil, settledAge + 2 * dt, 1, duration)
assert(model:GetAttribute("PrimeDriftVel") == 0, "Stale drift expires")
for frame = 1, 5 do
	fakeClock += dt
	mascot.drift(drift * (2 + frame * dt))
end
Screen.reduceMotion = true
mascot.update(0, dt, settledAge + 7 * dt, 260, nil, settledAge + 7 * dt, 1)
assert(model:GetAttribute("PrimeDriftVel") == 0, "Reduce Motion clears fresh drift")
assert(model:GetAttribute("PrimeBank") == 0, "Reduce Motion holds the extended pose upright")
mascot.destroy()
host:Destroy()
print(
	"Prime velocity bank, gameplay drift, unified sine wave, rest-length links, ring-free rounds and idle return passed"
)
