--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

-- Load the real mascot controller and builders with virtual Roblox module paths.
local nodes: { [string]: any } = {}
local modules: { [string]: any } = {
	["src/client/Sounds"] = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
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

local Mascot = load(node("src/client/Mascot"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Screen = load(node("src/client/Screen"))

local function mount(id: string)
	local host = roblox.Instance.new("Frame")
	local mascot = Mascot.create(host)
	mascot.colors("Crew", id)
	local root = assert(host:FindFirstChild("Mascot")) :: any
	local stage = assert(root:FindFirstChildWhichIsA("Frame")) :: any
	local body = assert(stage.StageBody:FindFirstChildWhichIsA("Frame")) :: any
	local back = assert(stage.SpectacleBack:FindFirstChildWhichIsA("Frame")) :: any
	local front = assert(stage.SpectacleFront:FindFirstChildWhichIsA("Frame")) :: any
	local allocated = #root:GetDescendants()
	assert(mascot.showcaseBounds(false) == mascot.showcaseBounds(true), id .. " changed showcase size")
	for _, item in stage:GetDescendants() do
		assert(not item:IsA("UICorner"), id .. " has a rounded effect")
		if item:IsA("UIGradient") then
			assert(#item.Color.Keypoints <= 20, id .. " exceeded the ColorSequence keypoint cap")
		end
	end
	return {
		root = root,
		body = body,
		back = back,
		front = front,
		pose = function(t: number, climbing: boolean)
			mascot.update(if climbing then 400 else 0, 1 / 60, t, 260, climbing, t, if climbing then 1 else 0)
			assert(mascot.activeEffects() <= Kit.mascotLimit, id .. " exceeded the mascot budget")
		end,
		finish = function()
			assert(#root:GetDescendants() == allocated, id .. " changed its pool size during animation")
			mascot.cancelFlight()
			assert(not stage.SpectacleBack.Visible and not stage.SpectacleFront.Visible)
			mascot.destroy()
			assert(#host:GetChildren() == 0, id .. " leaked its rig")
		end,
	}
end

local ladybug = mount("Ladybug")
local function assertOpaqueLadybug()
	local shellPanels, pixels = 0, 0
	for _, part in ladybug.body:GetChildren() do
		if part.Name == "WingSurface" then
			shellPanels += 1
		end
		-- Parts are transparent positioning frames. Their scanlines and outlines are paint.
		for _, fill in part:GetChildren() do
			if fill:IsA("GuiObject") then
				pixels += 1
				assert(
					part.Visible and fill.Visible and fill.BackgroundTransparency == 0,
					"Ladybug lost body paint"
				)
				local gradient = fill:FindFirstChildOfClass("UIGradient")
				if
					gradient
					and (part.Name == "WingSurface" or part.Name == "ShellSeam" or part.Name == "Body")
				then
					for _, key in gradient.Transparency.Keypoints do
						assert(key.Value == 0, "Ladybug has a transparent shell or body scanline")
					end
				end
			end
		end
	end
	assert(shellPanels == 2 and pixels > 0 and ladybug.body:FindFirstChild("Body"))
end
for _, climbing in { false, true, false } do
	for i = 1, 120 do
		ladybug.pose(i / 60, climbing)
		assertOpaqueLadybug()
	end
end
Screen.reduceMotion = true
ladybug.pose(2.1, true)
assertOpaqueLadybug()
Screen.reduceMotion = false
ladybug.finish()

local monarch = mount("Monarch")
local wings = {}
for _, pair in monarch.body:GetChildren() do
	if pair.Name == "WingSurface" then
		table.insert(wings, pair)
	end
end
assert(#wings == 2 and monarch.body.Thorax and monarch.body.Abdomen)

local function paintBounds(part: Frame): (number, number, number, number)
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	for _, fill in part:GetChildren() do
		if fill:IsA("Frame") and fill:FindFirstChildOfClass("UIGradient") then
			local x, y = fill.Position.X.Offset, fill.Position.Y.Offset
			left, top = math.min(left, x), math.min(top, y)
			right, bottom = math.max(right, x + fill.Size.X.Offset), math.max(bottom, y + fill.Size.Y.Offset)
		end
	end
	return left, top, right, bottom
end

local _, headTop = paintBounds(monarch.body.Head)
headTop += monarch.body.Head.Position.Y.Offset
local _, _, _, abdomenBottom = paintBounds(monarch.body.Abdomen)
local bodyHeight = monarch.body.Abdomen.Position.Y.Offset + abdomenBottom - headTop
local flightWings = assert(monarch.back:FindFirstChildWhichIsA("Frame"))

local function assertWingLayout(panel: Frame): string
	local left, top, right = paintBounds(panel)
	local side = if left + right < 0 then -1 else 1
	local forewing = top < 0
	local angle = math.rad(panel.Rotation)
	local c, s = math.cos(angle), math.sin(angle)
	local inner, outer = math.huge, -math.huge
	for _, fill in panel:GetChildren() do
		if fill:IsA("Frame") and fill:FindFirstChildOfClass("UIGradient") then
			-- Measure the painted rectangles relative to the centre of the 1 px hinge.
			local w, h = fill.Size.X.Offset / 2, fill.Size.Y.Offset / 2
			local dx, dy = fill.Position.X.Offset + w - 0.5, fill.Position.Y.Offset + h - 0.5
			local x, y = c * dx - s * dy, s * dx + c * dy
			local extentX, extentY = math.abs(c) * w + math.abs(s) * h, math.abs(s) * w + math.abs(c) * h
			if math.abs(y) <= 3 + extentY then
				inner = math.min(inner, math.max(0, math.abs(x) - extentX))
			end
			outer = math.max(outer, side * x + extentX)
		end
	end
	assert(inner <= 3, `Monarch wing paint is {inner} px away from the thorax centre column`)
	if forewing then
		assert(math.abs(top - headTop) <= 1, "Monarch's forewing top is level with its head")
		assert(outer >= 2 * (bodyHeight / 2), "Monarch's forewing must reach out from the thorax")
	end
	return `{side}/{forewing}`
end

local function sampleWingbeats(climbing: boolean): number
	local beats = 0
	local lastAngle, lastDelta = 0, 0
	for i = 1, 180 do
		monarch.pose(i / 60, climbing)
		local live: { [string]: Frame } = {}
		for _, name in { "Forewing", "Hindwing" } do
			assert(wings[1][name].Rotation == -wings[2][name].Rotation, "Monarch lost wing symmetry")
			for _, pair in wings do
				local panel = pair[name]
				assert(panel.Position == roblox.UDim2.fromOffset(0, 0), "Monarch moved a wing hinge")
				live[assertWingLayout(panel)] = panel
			end
		end
		if climbing then
			local count = 0
			for _, panel in flightWings:GetChildren() do
				if panel:IsA("Frame") then
					local source = assert(live[assertWingLayout(panel)])
					assert(panel.Position == source.Position and panel.Rotation == source.Rotation)
					count += 1
				end
			end
			assert(count == 4, "Monarch must have four CLIMB wing panels")
		end
		local angle = wings[1].Forewing.Rotation
		local delta = if i == 1 then 0 else angle - lastAngle
		if delta < 0 and lastDelta > 0 then
			beats += 1
		end
		lastAngle, lastDelta = angle, delta
	end
	return beats
end
local idleBeats = sampleWingbeats(false)
local climbBeats = sampleWingbeats(true)
assert(
	idleBeats > 0 and climbBeats > idleBeats,
	`Expected faster Monarch flutter in CLIMB: {idleBeats} vs {climbBeats}`
)
Screen.reduceMotion = true
monarch.pose(3.1, true)
local stillWing = wings[1].Forewing.Rotation
monarch.pose(3.9, true)
assert(wings[1].Forewing.Rotation == stillWing, "Monarch's flutter must stop with Reduce Motion")
Screen.reduceMotion = false
monarch.finish()

local frog = mount("SkyFrog")
assert(frog.root:FindFirstChild("BalloonBundle"))
local pond, fly, tip = frog.back.PixelPond, frog.front.PondFly, frog.front.TongueTip
local pads = 0
for _, child in pond:GetChildren() do
	pads += if child.Name == "LilyPad" then 1 else 0
end
assert(pads == 3)
frog.pose(0.6, true)
local firstWings, rippleSize = fly.WingsUp.Visible, pond.RippleRow.Size
frog.pose(0.64, true)
assert(fly.Visible and firstWings ~= fly.WingsUp.Visible and fly.WingsUp.Visible ~= fly.WingsDown.Visible)
frog.pose(1.39, true)
assert(fly.Visible and tip.Visible and pond.RippleRow.Size ~= rippleSize)
frog.pose(1.43, true)
assert(not fly.Visible and tip.Visible and tip.Position == fly.Position, "The frog missed its fly")
frog.pose(2.0, true)
assert(not tip.Visible and not fly.Visible)
frog.pose(2.91, true)
assert(fly.Visible and not tip.Visible, "The fly failed to respawn")
Screen.reduceMotion = true
frog.pose(3, true)
local stillFly = fly.Position
frog.pose(3.5, true)
assert(pond.Visible and fly.Position == stillFly and not tip.Visible)
Screen.reduceMotion = false
frog.finish()

local squirrel = mount("Squirrel")
assert(squirrel.root:FindFirstChild("BalloonBundle") and Kit.guiCount(squirrel.back) == 14)
squirrel.pose(1.76, true)
local acorn = squirrel.back.FallingAcorn
local oldPosition, oldSpin = acorn.Position, acorn.Rotation
assert(acorn.Visible and acorn:FindFirstChild("AcornCap"))
assert(squirrel.back.FallingHazelnut.Visible and squirrel.back.FallingLeaf.Visible)
squirrel.pose(1.80, true)
assert(
	acorn.Position.Y.Offset < oldPosition.Y.Offset and acorn.Rotation ~= oldSpin,
	"Acorns do not wrap and tumble"
)
Screen.reduceMotion = true
squirrel.pose(2, true)
for _, sprite in squirrel.back:GetChildren() do
	assert(not sprite.Visible, "Squirrel particles must stay hidden with Reduce Motion")
end
Screen.reduceMotion = false
squirrel.finish()

print("Package A mascot silhouettes, Ladybug opacity, frog catch cycle, Squirrel pool and teardown passed")
