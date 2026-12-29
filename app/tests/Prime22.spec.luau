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

local function rig()
	local stage = roblox.Instance.new("Frame")
	local body = roblox.Instance.new("Frame")
	body.Parent = stage
	local model, animate = build(body)
	local links = {}
	for i = 1, #rest - 1 do
		local layer = model:FindFirstChild("Spine" .. i) :: Frame
		local topLeft = Vector2.new(layer.Position.X.Offset, layer.Position.Y.Offset) - Vector2.one
		links[i] = {
			layer = layer,
			start = Kit.bodyAnchor(body, layer, reference, rest[i] - topLeft),
			finish = Kit.bodyAnchor(body, layer, reference, rest[i + 1] - topLeft),
		}
	end
	return stage, body, model, animate, links
end

local stage, body, model, animate, links = rig()
local idleStage, _, _, animateIdle, idleLinks = rig()
local head = model:FindFirstChild("Head") :: Frame
local headArt = (head:FindFirstChild("HeadArt") or head) :: Frame
local headPivot = Kit.bodyAnchor(nil, headArt, reference, Vector2.one)
local headTop = Kit.bodyAnchor(nil, headArt, reference, Vector2.new(1, 0))
local headBase = Kit.bodyAnchor(nil, headArt, reference, Vector2.new(1, -8))
local leftRoot = Kit.bodyAnchor(nil, model:FindFirstChild("LeftWing") :: Frame, reference, Vector2.one)
local rightRoot = Kit.bodyAnchor(nil, model:FindFirstChild("RightWing") :: Frame, reference, Vector2.one)
local fluke = Kit.bodyAnchor(body, "Fluke", reference)
local idleSpan = fluke().Y - links[1].start().Y
local flight = { phase = 0, power = 1, lift = 0, prep = 0, brake = 0, bob = 0, launch = nil :: number? }
Pixel.setFlight(stage, flight)
stage.Rotation = -8
local screenScale = roblox.Instance.new("UIScale")
screenScale.Scale = 1.6
screenScale.Parent = stage

local dt = 1 / 120
local function advance(state: "idle" | "climb")
	animate(dt, state)
	animateIdle(dt, "idle")
	for i, link in links do
		local start, finish = link.start(), link.finish()
		assert(
			math.abs((finish - start).Magnitude - (rest[i + 1] - rest[i]).Magnitude) <= 1,
			"Link length changed"
		)
		if i < #links then
			assert((finish - links[i + 1].start()).Magnitude <= 1, "Adjacent links separated")
		end
	end
end

assert(not model:FindFirstChild("LaunchFx", true), "Prime has no launch effect layer")
local duration = 4
local uncoilFrames = math.round(duration / dt)
for frame = 1, uncoilFrames do
	local age = frame * dt
	flight.lift = math.min(1, age / 0.18)
	model:SetAttribute("PrimeProgress", age / duration)
	flight.prep = if age < 0.15 then 1 else 0
	flight.launch = if age >= 0.15 then age - 0.15 else nil
	advance("climb")
	assert(model.Rotation == 0, "Prep and launch add no rig rotation")
	assert(math.abs(model.Position.Y.Offset) <= 3, "The rig only drifts with the hover bob")
end
flight.launch = nil

-- Compare the rendered bank to the leading head wave's velocity over a full stroke.
local low, high, samples = {}, {}, {}
local minBank, maxBank = 0, 0
local frames = 168
for frame = 1, frames + 2 do
	advance("climb")
	assert(fluke().Y - links[1].start().Y >= 1.45 * idleSpan, "Climb spans at least 1.45 times the idle coil")
	for i, link in links do
		local rotation = link.layer.Rotation
		low[i] = math.min(low[i] or rotation, rotation)
		high[i] = math.max(high[i] or rotation, rotation)
		assert(link.finish().Y > link.start().Y, link.layer.Name .. " trails downward")
	end
	local pivot = headPivot()
	local up = headTop() - pivot
	local bank = math.deg(math.atan2(up.X, -up.Y))
	local velocity = math.cos((uncoilFrames + frame) * dt * (2 * math.pi / 1.4))
	local base = headBase()
	assert((leftRoot() - base).Magnitude <= 10.5 * screenScale.Scale, "Left wing root stays under the head")
	assert((rightRoot() - base).Magnitude <= 10.5 * screenScale.Scale, "Right wing root stays under the head")
	samples[frame] = bank
	minBank = math.min(minBank, bank)
	maxBank = math.max(maxBank, bank)
	if math.abs(velocity) > 0.8 then
		assert(
			(links[1].start().X - links[1].finish().X) * velocity > 0,
			"Head leads the neck into the stroke"
		)
	end
	if math.abs(velocity) > 0.5 then
		assert(bank * velocity > 0, "Rendered head bank follows lateral velocity")
	end
end
assert(
	minBank >= -22 and minBank <= -16 and maxBank >= 16 and maxBank <= 22,
	"The head banks 16 to 22 degrees"
)
for i, link in links do
	assert(high[i] - low[i] >= 4, link.layer.Name .. " follows the stroke through at least four degrees")
end
local turns, direction = 0, math.sign(samples[1])
for i = 2, frames + 1 do
	if math.abs(samples[i]) > 0.5 then
		local side = math.sign(samples[i])
		if side ~= direction then
			turns += 1
		end
		direction = side
	end
end
assert(turns == 2, "The head changes banking direction twice per period")

flight.lift, flight.power = 0, 0
model:SetAttribute("PrimeProgress", 0)
for _ = 1, 240 do
	advance("idle")
end
for i, link in links do
	assert(
		(link.start() - idleLinks[i].start()).Magnitude <= 1,
		link.layer.Name .. " returns to its idle joint"
	)
end
assert((fluke() - idleLinks[#idleLinks].finish()).Magnitude <= 1, "Fluke returns to its idle joint")

local host = roblox.Instance.new("Frame")
local mascot = load(node("src/client/Mascot")).create(host)
mascot.colors("Sunrise", "NoillirkPrime")
for frame = 1, 60 do
	local age = frame / 60
	mascot.update(0, 1 / 60, age, 260, nil, age, math.min(1, age / 0.18), duration)
	assert(not host:FindFirstChild("PrimeComet", true), "No orbiting PrimeComet geometry")
end

mascot.destroy()
host:Destroy()
reference:Destroy()
stage:Destroy()
idleStage:Destroy()
print(
	"Prime downward extension, rest-length joints, full-spine wave, banking, attached effects and idle return passed"
)
