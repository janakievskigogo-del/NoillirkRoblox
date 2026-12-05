--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end

local modules: { [string]: any } = { ["src/client/Sounds"] = { play = function() end } }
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
		modules[path] = luau.load(fs.readFile(path .. ".luau"), { debugName = path, environment = env })()
	end
	return modules[path]
end

local build = load(node("src/client/Mascots/NoillirkPrime"))
local Pixel = load(node("src/client/Mascots/Pixel"))
local stage = roblox.Instance.new("Frame")
local body = roblox.Instance.new("Frame")
body.Parent = stage

-- Actual center of rotation, including Roblox's integer offset and floating-point anchor.
local function pivot(part: Frame): Vector2
	return Vector2.new(part.Position.X.Offset, part.Position.Y.Offset)
		+ Vector2.new(part.Size.X.Offset, part.Size.Y.Offset) * (Vector2.one / 2 - part.AnchorPoint)
end

local function sample(state: "idle" | "climb", frequency: number): number
	local model, animate = build(body)
	local segments: { Frame } = {}
	for _, part in model:GetChildren() do
		local index = part.Name:match("^Spine(%d+)$")
		if index then
			segments[tonumber(index) :: number] = part :: Frame
		end
	end
	assert(#segments >= 10 and #segments <= 14)
	local rest, first = {}, {}
	for i, part in segments do
		rest[i] = pivot(part).X
	end
	local flight = { phase = 0, power = 1, lift = 1, prep = 0, brake = 0, bob = 0 }
	Pixel.setFlight(stage, if state == "climb" then flight else nil)
	local firstCrest = 0
	local neckTravel, tailTravel = 0, 0
	local count = #model:GetDescendants()
	local frames = math.round(120 / frequency)
	local firstFrame, secondFrame = math.round(frames * 0.04), math.round(frames * 0.35)
	for frame = 1, frames + firstFrame do
		flight.phase = frame / frames % 1
		animate(1 / 120, state)
		local crest, largest = 0, -math.huge
		for i, part in segments do
			local dx = pivot(part).X - rest[i]
			if dx > largest then
				crest, largest = i, dx
			end
			if i == 1 then
				neckTravel = math.max(neckTravel, math.abs(dx))
			elseif i == #segments then
				tailTravel = math.max(tailTravel, math.abs(dx))
			end
			if frame == firstFrame then
				first[i] = { dx, part.Rotation }
			elseif frame == secondFrame then
				assert(math.abs(dx - first[i][1]) > 0.05, part.Name .. " moves between wave samples")
				assert(math.abs(part.Rotation - first[i][2]) > 0.05, part.Name .. " turns with its tangent")
			elseif frame == firstFrame + frames then
				assert(math.abs(dx - first[i][1]) < 0.3, part.Name .. " returns after one wave period")
			end
		end
		if frame == firstFrame then
			firstCrest = crest
		elseif frame == secondFrame then
			assert(
				firstCrest > 1 and crest >= firstCrest + 2 and crest < #segments,
				state .. " crest travels toward the tail"
			)
		end
	end
	assert(tailTravel > neckTravel * 1.2, state .. " wave grows toward the fluke")
	assert(#model:GetDescendants() == count, "Slither reuses its entire rig")
	animate(0, state)
	for i, part in segments do
		assert(pivot(part).X == rest[i] and part.Rotation == 0, "Reduce Motion freezes every joint")
	end
	model:Destroy()
	assert(#body:GetDescendants() == 0, "Prime teardown releases every wing and spine segment")
	return tailTravel
end

local idleTravel = sample("idle", 0.5)
local climbTravel = sample("climb", 1.4)
assert(climbTravel > idleTravel * 1.8, "Prime whips its tail farther in CLIMB")
stage:Destroy()
print("Prime head-to-tail crest travel, segment tangents, tail whip, Reduce Motion and teardown passed")
