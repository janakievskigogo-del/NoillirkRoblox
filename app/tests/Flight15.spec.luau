--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

-- Load the client controllers with Roblox instances and virtual module paths.
local nodes: { [string]: any } = {}
local modules: { [string]: any } = {}
local random = {
	new = function(seed: number)
		local state = seed
		local function nextNumber(_self: any, low: number, high: number): number
			state = state * 48271 % 2147483647
			return low + (high - low) * state / 2147483647
		end
		return {
			NextNumber = nextNumber,
			NextInteger = function(self: any, low: number, high: number): number
				return math.floor(nextNumber(self, low, high + 1))
			end,
		}
	end,
}

local function node(path: string): any
	if not nodes[path] then
		nodes[path] = setmetatable({ path = path }, {
			__index = function(_, key: string): any
				if key == "Parent" then
					return node(assert(path:match("(.+)/[^/]+$")))
				elseif key == "FindFirstChild" then
					return function(_, name: string)
						local child = path .. "/" .. name
						return if fs.isFile(child .. ".luau") then node(child) else nil
					end
				elseif key == "IsA" then
					return function(_, class: string)
						return class == "ModuleScript"
					end
				end
				return node(path .. "/" .. key)
			end,
		})
	end
	return nodes[path]
end

local function load(module: any): any
	local path: string = module.path
	if not modules[path] then
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		local env: { [string]: any } = table.clone(roblox)
		env.script = module
		env.require = load
		env.Random = random
		env.game = {
			GetService = function()
				local shared = node("src/shared")
				return {
					Shared = shared,
					WaitForChild = function()
						return shared
					end,
				}
			end,
		}
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

modules["src/client/Sounds"] = setmetatable({}, {
	__index = function()
		return function() end
	end,
}) :: any
local Mascot = load(node("src/client/Mascot"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Screen = load(node("src/client/Screen"))
local Vector2, Color3, UDim2 = roblox.Vector2, roblox.Color3, roblox.UDim2

local function framesNamed(root: Instance, name: string): { Frame }
	local matches: { Frame } = {}
	for _, child in root:GetDescendants() do
		if child.Name == name and child:IsA("Frame") then
			table.insert(matches, child)
		end
	end
	return matches
end

local function checkArt(root: Instance, colors: { string })
	local found: { [string]: boolean } = {}
	for _, child in root:GetDescendants() do
		assert(not child:IsA("UICorner"), "Flight art uses square pixel geometry")
		if child:IsA("UIGradient") then
			local keys = child.Color.Keypoints
			assert(
				#keys <= 20 and #child.Transparency.Keypoints <= 20,
				"Gradient fits Roblox's keypoint limit"
			)
			for _, key in keys do
				found[key.Value:ToHex():lower()] = true
			end
		end
	end
	for _, hex in colors do
		assert(found[hex], "Missing shaded pixel color #" .. hex)
	end
end

type Stage = {
	host: Frame,
	mascot: any,
	stage: Frame,
	body: Frame,
	model: Frame,
	back: CanvasGroup,
	front: CanvasGroup,
}

local function create(id: string): Stage
	local host = roblox.Instance.new("Frame")
	local mascot = Mascot.create(host)
	mascot.colors("Crew", id)
	mascot.layout(1)
	mascot.update(0, 0, 0, 260, false)
	local rig = assert(host:FindFirstChild("Mascot"))
	local stage = assert(rig:FindFirstChildWhichIsA("Frame"))
	local body = assert(stage:FindFirstChild("StageBody")) :: Frame
	local model = assert(body:FindFirstChildWhichIsA("Frame"))
	local back = assert(stage:FindFirstChild("SpectacleBack")) :: CanvasGroup
	local front = assert(stage:FindFirstChild("SpectacleFront")) :: CanvasGroup
	assert(back.ZIndex < body.ZIndex and body.ZIndex < front.ZIndex)
	assert(mascot.showcaseBounds(false) == mascot.showcaseBounds(true), id .. " keeps its showcase scale")
	return {
		host = host,
		mascot = mascot,
		stage = stage,
		body = body,
		model = model,
		back = back,
		front = front,
	}
end

local balloon = create("HotAirBalloon")
local envelope = assert(balloon.model:FindFirstChild("Envelope"))
local basket = assert(balloon.model:FindFirstChild("WovenBasket"))
checkArt(envelope, { "e0624f", "c44b3c", "f98b75", "fff3d9", "f6e7c8", "e5cfa6" })
checkArt(basket, { "b47c43", "8b5a2b", "6b4220" })
local fillHeight, fillWidth = 0, 0
local goreRows: { [number]: { [number]: string } } = {}
local cream = { ["fff3d9"] = true, ["f6e7c8"] = true, ["e5cfa6"] = true }
for _, row in envelope:GetChildren() do
	local gradient = row:FindFirstChildOfClass("UIGradient")
	if row:IsA("Frame") and gradient then
		local x, y = row.Position.X.Offset, row.Position.Y.Offset
		fillHeight = math.max(fillHeight, y + row.Size.Y.Offset)
		fillWidth = math.max(fillWidth, x + row.Size.X.Offset)
		local cells = goreRows[y] or {}
		for offset = 0, row.Size.X.Offset - 3, 3 do
			local sample = (offset + 1.5) / row.Size.X.Offset
			for _, key in gradient.Color.Keypoints do
				if key.Time > sample then
					break
				end
				cells[(x + offset) / 3 + 1] = if cream[key.Value:ToHex():lower()] then "C" else "R"
			end
		end
		goreRows[y] = cells
	end
end
assert(fillHeight == 51 and fillWidth == 57, "Envelope grows from 39 by 33 to 57 by 51 pixels")
for y = 15, 30, 3 do
	local cells = table.concat(goreRows[y])
	local _, boundaries = cells:gsub("CR", "")
	assert(
		#cells == 19 and cells:sub(1, 1) == "R" and cells:sub(-1) == "R" and boundaries == 3,
		"Seven continuous gores alternate down the middle of the envelope"
	)
end
local net = assert(balloon.model:FindFirstChild("RopeNet"))
assert(#net:GetChildren() <= 5, "The crown net leaves the vertical stripes visible")
local equatorBands = 0
for _, rope in net:GetChildren() do
	assert(
		rope:IsA("Frame") and rope.Size.Y.Offset == 1 and rope.BackgroundColor3 == Color3.fromHex("#4A2A22")
	)
	if rope.Rotation == 0 then
		assert(rope.Size.X.Offset >= 55 and rope.Position.Y.Offset == -20)
		equatorBands += 1
	else
		assert(
			rope.Position.Y.Offset + math.abs(math.sin(math.rad(rope.Rotation))) * rope.Size.X.Offset / 2
				< -30
		)
	end
end
assert(equatorBands == 1, "One band crosses the equator")
assert(balloon.model:FindFirstChild("Sandbag1") and balloon.model:FindFirstChild("Sandbag2"))
assert(#assert(balloon.model:FindFirstChild("SuspensionCables")):GetChildren() == 4)
local cloud = assert(framesNamed(balloon.back, "BalloonCloud")[1])
local sun = assert(framesNamed(balloon.back, "PixelSun")[1])
local cloudRow = assert(cloud:FindFirstChildWhichIsA("Frame"))
local sunRow = assert(sun:FindFirstChildWhichIsA("Frame"))
local sunWidths: { [number]: number } = {}
for _, row in sun:GetChildren() do
	if row:IsA("Frame") and row:FindFirstChildOfClass("UIGradient") then
		assert(row.Size.Y.Offset == 3 and row.Rotation == 0)
		local y = row.Position.Y.Offset
		sunWidths[y] = (sunWidths[y] or 0) + row.Size.X.Offset
	end
end
for y = 0, 42, 3 do
	assert(
		sunWidths[y] == 45 - 6 * math.max(0, 4 - math.min(y, 42 - y) / 3),
		"Sun has stepped octagonal edges"
	)
end
local burner = assert(framesNamed(balloon.front, "BurnerFlame")[1])
local burnerFrames = burner:GetChildren()
assert(#burnerFrames == 4)
assert(not balloon.back.Visible and not balloon.front.Visible)
for _, frame in burnerFrames do
	assert((frame :: Frame).Visible == false, "No burner tongue in idle")
end
balloon.mascot.update(400, 1 / 60, 1 / 60, 260, true)
assert(cloudRow.BackgroundTransparency > 0.8 and sunRow.BackgroundTransparency > 0.8)
local seen: { [Instance]: boolean } = {}
local firstBurnerPosition = burner.Position
for i = 2, 60 do
	balloon.mascot.update(400, 1 / 60, i / 60, 260, true)
	local count = 0
	for _, frame in burnerFrames do
		if (frame :: Frame).Visible then
			count += 1
			seen[frame] = true
		end
	end
	assert(count == 1, "Only one pooled flame frame is visible")
	assert(balloon.mascot.activeEffects() <= Kit.mascotLimit)
end
for _, frame in burnerFrames do
	assert(seen[frame], "Every tongue participates in the burner cycle")
end
assert(cloudRow.BackgroundTransparency < 0.2 and sunRow.BackgroundTransparency == 0)
assert(burner.Position ~= firstBurnerPosition, "The burner follows the rising basket")
local frontMount = assert(balloon.front:FindFirstChildWhichIsA("Frame"))
local nozzle = Kit.bodyAnchor(balloon.body, "BurnerNozzle", frontMount, Vector2.zero)()
assert(burner.Position == UDim2.fromOffset(nozzle.X, nozzle.Y), "The flame is seated in the open neck")
checkArt(balloon.stage, { "ffe9a3", "ffd36b", "ff8a22", "ffc446" })

Screen.reduceMotion = true
balloon.mascot.update(400, 1 / 60, 2, 260, true)
local staticFlame = burner.Position
local staticCloud = cloud.Position
balloon.mascot.update(400, 1 / 60, 3, 260, true)
assert(burner.Position == staticFlame and cloud.Position == staticCloud)
Screen.reduceMotion = false
balloon.mascot.cancelFlight()
assert(not balloon.back.Visible and not balloon.front.Visible)
for _, frame in burnerFrames do
	assert(not (frame :: Frame).Visible)
end
balloon.mascot.destroy()
assert(#balloon.host:GetChildren() == 0)
print("Hot-Air Balloon shaded envelope, net, burner, sky fade, Reduce Motion and teardown passed")

local TRAVEL = {
	JellyPuff = Vector2.new(0, -1),
	Axolotl = Vector2.new(0.6, -1),
	Dragonfly = Vector2.new(1, -0.55),
}
for id, travel in TRAVEL do
	local showcase = create(id)
	local lines = framesNamed(showcase.stage, "WindLine")
	local dashes = framesNamed(showcase.stage, "WindDash")
	assert(#lines == 5 and #dashes == 5, id .. " has exactly ten reusable wind segments")
	for i, line in lines do
		assert(line.Parent == showcase.model and dashes[i].Parent == showcase.model)
		assert(line.Size.X.Offset >= 12 and line.Size.X.Offset + 3 + dashes[i].Size.X.Offset <= 40)
		assert(line.Size.Y.Offset >= 2 and line.Size.Y.Offset <= 3)
	end
	local function sample(climbing: boolean, start: number)
		local previous: { [Frame]: Vector2 } = {}
		local distance, steps, maxVisible, maxOpacity = 0, 0, 0, 0
		for i = 1, 100 do
			showcase.mascot.update(if climbing then 400 else 0, 1 / 60, start + i / 60, 260, climbing)
			assert(showcase.mascot.activeEffects() <= Kit.mascotLimit, id .. " fits the live GUI budget")
			local visible = 0
			for j, line in lines do
				local dash = dashes[j]
				assert(line.Visible == dash.Visible)
				if line.Visible then
					visible += 1
					local point = Vector2.new(line.Position.X.Offset, line.Position.Y.Offset)
					local tail = Vector2.new(dash.Position.X.Offset, dash.Position.Y.Offset)
					assert((point - tail):Dot(travel.Unit) > 12, "Each streak has a separated trailing dash")
					local from = previous[line]
					if from and (point - from).Magnitude < 10 then
						distance += (from - point):Dot(travel.Unit)
						steps += 1
					end
					previous[line] = point
					maxOpacity = math.max(maxOpacity, 1 - line.BackgroundTransparency)
				else
					previous[line] = nil
				end
			end
			maxVisible = math.max(maxVisible, visible)
		end
		assert(steps > 0 and distance > 0, id .. " streams its wake opposite to travel")
		return maxVisible, maxOpacity, distance / steps
	end

	local idleCount, idleOpacity, idleSpeed = sample(false, 0)
	local climbCount, climbOpacity, climbSpeed = sample(true, 2)
	assert(idleCount > 0 and idleCount <= 2 and climbCount > idleCount)
	assert(idleOpacity < climbOpacity and climbSpeed > 2 * idleSpeed)
	assert(
		#framesNamed(showcase.stage, "WindLine") == #lines
			and #framesNamed(showcase.stage, "WindDash") == #dashes
	)
	checkArt(showcase.stage, {})

	Screen.reduceMotion = true
	showcase.mascot.update(400, 1 / 60, 4, 260, true)
	for i, line in lines do
		assert(not line.Visible and not dashes[i].Visible, "Reduce Motion hides the dash pool")
	end
	Screen.reduceMotion = false
	showcase.mascot.destroy()
	assert(#showcase.host:GetChildren() == 0, id .. " destroys its pooled wake with the mascot")
end
print("Three pooled flight wakes passed")
