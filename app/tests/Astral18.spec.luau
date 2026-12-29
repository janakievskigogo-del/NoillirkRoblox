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
local reference = roblox.Instance.new("Frame")
local griffin, pose = load(node("src/client/Mascots/AstralSovereign"))(body)
local near, far = griffin.NearWing, griffin.FarWing
local geometryCount = Kit.guiCount(griffin)
assert(geometryCount + 1 <= 225, "The griffin body fits within 225 GUI objects")
pose(0, "idle")

local function offset(position: UDim2): Vector2
	return Vector2.new(position.X.Offset, position.Y.Offset)
end

-- Sample the painted strips, including transparent gaps between primary feathers.
local function painted(part: Frame, point: Vector2): boolean
	for _, strip in part:GetChildren() do
		if not strip:IsA("Frame") or strip.BackgroundTransparency >= 1 then
			continue
		end
		local size = offset(strip.Size)
		local p = point - offset(strip.Position) + size * strip.AnchorPoint
		if p.X < 0 or p.Y < 0 or p.X >= size.X or p.Y >= size.Y then
			continue
		end
		local gradient = strip:FindFirstChildOfClass("UIGradient")
		if not gradient then
			return true
		end
		local t = if gradient.Rotation == 90 then p.Y / size.Y else p.X / size.X
		local keys = gradient.Transparency.Keypoints
		for i = 1, #keys - 1 do
			if
				t >= keys[i].Time
				and t <= keys[i + 1].Time
				and keys[i].Value == 0
				and keys[i + 1].Value == 0
			then
				return true
			end
		end
	end
	return false
end

-- Cache corners in joint space. Only the joints move during a flap.
local function silhouette(part: Frame)
	local corners = {}
	for _, strip in part:GetChildren() do
		if strip:IsA("Frame") and strip.BackgroundTransparency < 1 and strip.Name ~= "HaloStar" then
			local size = offset(strip.Size)
			local base = offset(strip.Position) - size * strip.AnchorPoint
			for _, corner in { Vector2.zero, Vector2.new(size.X, 0), Vector2.new(0, size.Y), size } do
				table.insert(corners, base + corner)
			end
		end
	end
	assert(#corners > 0, part.Name .. " has visible pixels")
	local origin = Kit.bodyAnchor(body, part, reference, Vector2.zero)
	local xAxis = Kit.bodyAnchor(body, part, reference, Vector2.xAxis)
	local yAxis = Kit.bodyAnchor(body, part, reference, Vector2.yAxis)
	return function(socket: Vector2)
		local start = origin()
		local x, y = xAxis() - start, yAxis() - start
		local top, radius, tip = math.huge, 0, start
		for _, corner in corners do
			local p = start + x * corner.X + y * corner.Y
			local reach = (p - socket).Magnitude
			top = math.min(top, p.Y)
			if reach > radius then
				radius, tip = reach, p
			end
		end
		return top, radius, tip
	end
end

local function wing(arm: Frame)
	local outer = arm:FindFirstChild(arm.Name .. "Outer") :: Frame
	local wrist = offset(outer.Position)
	assert(wrist.X <= -24, "Each wrist extends behind its own shoulder")
	assert(painted(arm, Vector2.zero) and painted(griffin.Torso, offset(arm.Position)), "Seated shoulder")
	assert(painted(arm, wrist) and painted(outer, Vector2.zero), "Both panels cover their wrist pivot")
	local armEnd = Kit.bodyAnchor(body, arm, reference, wrist)
	local panelRoot = Kit.bodyAnchor(body, outer, reference, Vector2.zero)
	local root = Kit.bodyAnchor(body, arm, reference, Vector2.zero)
	local innerShape, outerShape = silhouette(arm), silhouette(outer)
	return function(headTop: number)
		assert((armEnd() - panelRoot()).Magnitude < 0.001, arm.Name .. " has a zero-pixel wrist gap")
		local socket = root()
		local armTop = innerShape(socket)
		local panelTop, span, tip = outerShape(socket)
		local top = math.min(armTop, panelTop)
		assert(headTop - top <= span and tip.X < socket.X, arm.Name .. " sweeps back from the shoulder")
		return socket, top, tip
	end
end

assert(
	far.ZIndex < griffin.Torso.ZIndex and near.ZIndex > griffin.Torso.ZIndex,
	"Far and near wings layer around the body"
)
local nearShape, farShape = wing(near), wing(far)
local head = silhouette(griffin.Head)
local flight = { phase = 0, power = 1, lift = 1, prep = 0, brake = 0, bob = 0 }
local sweeps = {}
for _, state in { "idle", "climb" } do
	Pixel.setFlight(stage, if state == "climb" then flight else nil)
	local low, high, flexLow, flexHigh = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, 240 do
		flight.phase = (i / 60 * Kit.astralFrequency) % 1
		pose(1 / 60, state)
		local headTop = head(Vector2.zero)
		local right, nearTop, nearTip = nearShape(headTop)
		local left, farTop, farTip = farShape(headTop)
		assert(math.abs(right.X - left.X) >= 6, "Shoulder sockets remain at least six pixels apart")
		assert(farTop < nearTop - 3 and (farTip - nearTip).Magnitude >= 12, "Both wing fans stay visible")
		low, high = math.min(low, near.Rotation), math.max(high, near.Rotation)
		flexLow, flexHigh =
			math.min(flexLow, near.NearWingOuter.Rotation), math.max(flexHigh, near.NearWingOuter.Rotation)
	end
	assert(flexHigh - flexLow > 1, "The outer primaries flex independently")
	sweeps[state] = high - low
end
assert(sweeps.idle > 2 and sweeps.climb > sweeps.idle * 2, "Climb has a stronger wingbeat than idle")

local function stillPose(state)
	pose(0, state)
	local result = {}
	for _, part in griffin:GetDescendants() do
		if part:IsA("Frame") then
			table.insert(result, { part, part.Position, part.Rotation, part.BackgroundTransparency })
		end
	end
	pose(1 / 30, "climb")
	pose(0, state)
	for _, item in result do
		assert(
			item[1].Position == item[2]
				and item[1].Rotation == item[3]
				and item[1].BackgroundTransparency == item[4],
			"Reduce Motion restores the same geometry and starlight"
		)
	end
end
stillPose("idle")
stillPose("climb")
for _, item in griffin:GetDescendants() do
	if item:IsA("UIGradient") then
		assert(#item.Color.Keypoints <= 20 and #item.Transparency.Keypoints <= 20)
	end
end
assert(Kit.guiCount(griffin) == geometryCount, "The griffin reuses all of its geometry")
Pixel.setFlight(stage, nil)
griffin:Destroy()
assert(
	#body:GetChildren() == 0 and near.Parent == nil and far.Parent == nil,
	"Teardown releases both wing assemblies"
)
stage:Destroy()
reference:Destroy()
print("Astral shoulder separation, painted wrist seams, wingbeat, Reduce Motion and teardown passed")
