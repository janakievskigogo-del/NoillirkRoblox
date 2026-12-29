--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local modules: { [string]: any } = {}
local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			return node(if key == "Parent" then assert(path:match("(.+)/[^/]+$")) else path .. "/" .. key)
		end,
	})
end

local function load(module: any): any
	local path: string = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script = module
		env.require = load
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

modules["src/client/Sounds"] = setmetatable({}, {
	__index = function()
		return function() end
	end,
}) :: any
local Pixel = load(node("src/client/Mascots/Pixel"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Vector2 = roblox.Vector2

local stage = roblox.Instance.new("Frame")
local body = roblox.Instance.new("Frame")
body.Parent = stage
local prime, animate = load(node("src/client/Mascots/NoillirkPrime"))(body)
local count = Kit.guiCount(prime)
local stageSpace = roblox.Instance.new("Frame")

-- Test the actual packed pixels immediately above and below the wrist. Both
-- opaque rows must share an edge for the entire flap, including at its extremes.
local function seam(wing: Frame, x: number): (() -> Vector2, () -> Vector2)
	local y = -11
	local function edge(rowY: number, edgeY: number): () -> Vector2
		for _, strip in wing:GetChildren() do
			if not strip:IsA("Frame") or strip.Position.Y.Offset ~= rowY then
				continue
			end
			local gradient = strip:FindFirstChildOfClass("UIGradient")
			if gradient then
				local offset = x - strip.Position.X.Offset
				local u = offset / strip.Size.X.Offset
				local keys = gradient.Transparency.Keypoints
				for i = 1, #keys - 1, 2 do
					if keys[i].Value == 0 and keys[i].Time < u and u < keys[i + 1].Time then
						return Kit.bodyAnchor(body, strip, stageSpace, Vector2.new(offset, edgeY))
					end
				end
			end
		end
		error("The wing has a hole at its wrist")
	end
	return edge(y - 3, 3), edge(y, 0)
end

local neck = prime.Spine1
local left, right = prime.LeftWing, prime.RightWing
local leftInner, leftOuter = seam(left, -18.5)
local rightInner, rightOuter = seam(right, 20.5)
local leftSocket = Kit.bodyAnchor(body, neck.LeftShoulder, stageSpace)
local rightSocket = Kit.bodyAnchor(body, neck.RightShoulder, stageSpace)
local leftRoot = Kit.bodyAnchor(body, left, stageSpace, Vector2.one)
local rightRoot = Kit.bodyAnchor(body, right, stageSpace, Vector2.one)
local parts = { prime.Head }
for i = 1, 10 do
	table.insert(parts, prime["Spine" .. i])
end

local initialPosition, initialAngle = {}, {}
for i, segment in parts do
	initialPosition[i] = Vector2.new(segment.Position.X.Offset, segment.Position.Y.Offset)
	initialAngle[i] = segment.Rotation
end

local maxSweep = 0
for _, state in { "idle", "climb" } do
	local flight = { phase = 0, power = 1, lift = 1, prep = 0, brake = 0, bob = 0 }
	Pixel.setFlight(stage, if state == "climb" then flight else nil)
	local travel, angled = {}, {}
	for i = 1, 150 do
		animate(1 / 60, state)
		assert((leftInner() - leftOuter()).Magnitude < 0.001, "Left wrist seam has 0 px gap")
		assert((rightInner() - rightOuter()).Magnitude < 0.001, "Right wrist seam has 0 px gap")
		assert((leftRoot() - leftSocket()).Magnitude < 0.001, "Left shoulder seam has 0 px gap")
		assert((rightRoot() - rightSocket()).Magnitude < 0.001, "Right shoulder seam has 0 px gap")
		local bank = (left.Rotation + right.Rotation) * 0.5
		if state == "idle" or i > 26 then
			local axis = if state == "idle" then neck else prime.Head
			assert(math.abs(bank - axis.Rotation) < 0.001, "The wingbeat is mirrored around the banking axis")
		end
		maxSweep = math.max(maxSweep, math.abs(left.Rotation - bank))
		for j, segment in parts do
			local position = Vector2.new(segment.Position.X.Offset, segment.Position.Y.Offset)
			travel[j] = math.max(travel[j] or 0, (position - initialPosition[j]).Magnitude)
			angled[j] = angled[j] or math.abs(segment.Rotation - initialAngle[j]) > 0.5
		end
	end
	for i, segment in parts do
		if segment == prime.Head and state == "idle" then
			assert(travel[i] >= 1 and travel[i] < travel[2], "Head counter-sway dampens neck travel")
		else
			assert(
				travel[i] >= (if state == "idle" then 2 else 5),
				segment.Name .. " follows the full-body wave"
			)
		end
		assert(angled[i], segment.Name .. " follows the local slope")
	end
end
assert(maxSweep >= 25, "Prime reaches a full wingbeat")
assert(Kit.guiCount(prime) == count, "The Prime animation reuses its geometry")
animate(0, "idle")
assert(left.Rotation == 0 and right.Rotation == 0, "Prime has a stable Reduce Motion pose")
prime:Destroy()

local astral, animateAstral = load(node("src/client/Mascots/AstralSovereign"))(body)
local paws = { astral.NearPawUpper.NearPaw, astral.FarPawUpper.FarPaw }
local talons = { astral.NearTalonUpper.NearTalon, astral.FarTalonUpper.FarTalon }
animateAstral(0, "idle")

-- Measure painted strips at the standing foot, so an empty joint cannot count as a leg.
local function pixels(part: Frame): { Rect }
	local strips = {}
	for _, strip in part:GetChildren() do
		if strip:IsA("Frame") and strip.BackgroundTransparency < 1 and strip.Name ~= "HaloStar" then
			local width, height = strip.Size.X.Offset, strip.Size.Y.Offset
			local origin = Kit.bodyAnchor(body, strip, stageSpace, Vector2.zero)()
			table.insert(strips, roblox.Rect.new(origin, origin + Vector2.new(width, height)))
		end
	end
	return strips
end

local crown, breast = math.huge, -math.huge
for _, strip in pixels(astral.Head) do
	crown = math.min(crown, strip.Min.Y)
end
for _, strip in pixels(astral.Torso) do
	if strip.Max.X >= astral.NearWing.Position.X.Offset then
		breast = math.max(breast, strip.Max.Y)
	end
end
local previousRight, ground = -math.huge, -math.huge
for _, foot in { paws[2], paws[1], talons[2], talons[1] } do
	local strips = pixels(foot)
	local sole = -math.huge
	for _, strip in strips do
		sole = math.max(sole, strip.Max.Y)
	end
	local left, right = math.huge, -math.huge
	for _, strip in strips do
		if strip.Max.Y >= sole - 3 then
			left, right = math.min(left, strip.Min.X), math.max(right, strip.Max.X)
		end
	end
	assert(sole > breast and right - left >= 6, foot.Name .. " visibly supports the body")
	assert(left > previousRight, foot.Name .. " has a separate footprint")
	ground, previousRight = math.max(ground, sole), right
end
local legShare = (ground - breast) / (ground - crown)
assert(legShare >= 0.35 and legShare <= 0.45, "Astral's standing legs occupy about 40% of its height")

local sawStride = false
Pixel.setFlight(stage, nil)
for _ = 1, 235 do
	animateAstral(1 / 60, "climb")
	sawStride = sawStride or math.abs(talons[1].Rotation - talons[2].Rotation) >= 8
end
for _, lower in { paws[1], paws[2], talons[1], talons[2] } do
	assert(lower.Rotation >= 30, "Astral tucks its lower legs in flight")
	assert(math.abs(lower.Parent.Rotation) >= 3, "Astral pivots its upper legs independently")
end
assert(sawStride, "Astral offsets the far and near talon strokes")
astral:Destroy()
assert(#body:GetChildren() == 0, "Royal rig teardown releases all geometry")
stage:Destroy()
stageSpace:Destroy()

print("Royal spine travel, shoulder sockets, zero-gap wings, articulated legs and teardown passed")
