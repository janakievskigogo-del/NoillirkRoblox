--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function moduleAt(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key: string)
			if key == "Parent" then
				return moduleAt(assert(path:match("(.+)/[^/]+$")))
			elseif key == "FindFirstChild" then
				return function(_, name: string)
					local child = path .. "/" .. name
					return if fs.isFile(child .. ".luau") then moduleAt(child) else nil
				end
			elseif key == "IsA" then
				return function(_, class: string)
					return class == "ModuleScript"
				end
			end
			return moduleAt(path .. "/" .. key)
		end,
	})
end

local shared = moduleAt("src/shared")
local modules: { [string]: any } = {
	["src/client/Sounds"] = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
}
local function load(module: any): any
	local path: string = module.path
	if not modules[path] then
		local env: { [string]: any } = table.clone(roblox)
		env.script, env.require = module, load
		env.game = {
			GetService = function()
				return {
					Shared = shared,
					WaitForChild = function()
						return shared
					end,
				}
			end,
		}
		env.Random = {
			new = function()
				return {
					NextNumber = function(_, first: number?, last: number?)
						return ((first or 0) + (last or 1)) / 2
					end,
					NextInteger = function(_, first: number, last: number)
						return math.floor((first + last) / 2)
					end,
				}
			end,
		}
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Mascot = load(moduleAt("src/client/Mascot"))
local Screen = load(moduleAt("src/client/Screen"))
local Vector2 = roblox.Vector2
Screen.reduceMotion = true

local function torsoCenter(id: string): Vector2
	local build = load(moduleAt("src/client/Mascots/" .. id))
	local model: Frame = build(roblox.Instance.new("Frame"))
	local center, widest = Vector2.zero, 0
	for _, part in model:GetChildren() do
		local min = Vector2.new(math.huge, math.huge)
		local max = Vector2.new(-math.huge, -math.huge)
		for _, pixel in part:GetChildren() do
			if pixel:IsA("Frame") and pixel.BackgroundTransparency == 0 then
				local x, y = pixel.Position.X.Offset, pixel.Position.Y.Offset
				min = Vector2.new(math.min(min.X, x), math.min(min.Y, y))
				max = Vector2.new(
					math.max(max.X, x + pixel.Size.X.Offset),
					math.max(max.Y, y + pixel.Size.Y.Offset)
				)
			end
		end
		-- The torso is the widest opaque pixel layer in both rigs.
		if max.X - min.X > widest then
			local x, y = part.Position.X, part.Position.Y
			local origin = Vector2.new(
				x.Offset + x.Scale * model.Size.X.Offset,
				y.Offset + y.Scale * model.Size.Y.Offset
			)
			center = origin + (min + max) / 2
			widest = max.X - min.X
		end
	end
	assert(widest > 0, id .. " has no visible torso")
	model:Destroy()
	return center
end

assert(torsoCenter("CometGecko") == torsoCenter("SolarKoi"), "Visible torso centers differ")

local function stageFit(id: string, mode: string): (number, Vector2, number)
	local host = roblox.Instance.new("Frame")
	local home = mode == "Home"
	local climbing = mode == "CLIMB"
	local shop = home == false and mode ~= "Round"
	if shop then
		host.Name = "Showcase"
		host.AbsolutePosition = Vector2.zero
	end
	local mascot = Mascot.create(host)
	mascot.colors("Crew", id)
	local bounds = mascot.showcaseBounds(climbing, home)
	local scale, pivot = 0.9, Vector2.new(-45, 230)
	if home then
		pivot = Vector2.new(0, 275)
	elseif shop then
		scale, pivot = Mascot.fitShowcase(bounds, Vector2.new(375, 320))
	end
	local root = assert(host:FindFirstChild("Mascot")) :: Frame
	local stage = assert(root:FindFirstChildWhichIsA("Frame"))
	local tailScale: UIScale? = nil
	local tailOrigin: Frame? = nil
	if shop and id == "CometGecko" then
		local canvas = assert(stage:FindFirstChild("SpectacleBack")) :: CanvasGroup
		local back = assert(canvas:FindFirstChildWhichIsA("Frame"))
		canvas.AbsoluteSize = Vector2.new(920, 820)
		back.AbsolutePosition = Vector2.new(70, 120)
		tailOrigin = back
		local tail = assert(back:FindFirstChildWhichIsA("Frame"))
		tailScale = assert(tail:FindFirstChildOfClass("UIScale"))
	end
	mascot.layout(scale, home)
	mascot.perch(pivot.X, 0)
	mascot.update(if climbing then 400 else 0, 0, 0, pivot.Y, climbing)
	if tailScale and tailOrigin then
		assert(tailScale.Scale > 0 and tailScale.Scale < 0.6, "The comet stream fits behind the Shop anchor")
		if not climbing then
			tailOrigin.AbsolutePosition = Vector2.new(330, 120)
			mascot.update(400, 0, 0, pivot.Y, true)
			assert(tailScale.Scale == 1, "Reduce Motion shows the full stream in CLIMB")
			mascot.update(0, 0, 0, pivot.Y, false)
			assert(math.abs(tailScale.Scale - 0.6) < 1e-6, "Reduce Motion restores the short stream in IDLE")
		end
	end
	local stageScale = assert(stage:FindFirstChildOfClass("UIScale")).Scale
	local anchor = mascot.position() + Vector2.new(stage.Position.X.Offset, stage.Position.Y.Offset) * scale
	mascot.destroy()
	return scale, anchor, stageScale
end

for _, mode in { "IDLE", "CLIMB", "Home", "Round" } do
	local koiScale, koiAnchor, koiStageScale = stageFit("SolarKoi", mode)
	local geckoScale, geckoAnchor, geckoStageScale = stageFit("CometGecko", mode)
	assert(koiScale == geckoScale and koiStageScale == geckoStageScale, mode .. " body fits differ")
	assert(koiAnchor == geckoAnchor, mode .. " stage anchors differ")
end

print("Comet Gecko and Solar Koi share the Shop IDLE, Shop CLIMB, Home and round stage anchors")

Screen.reduceMotion = false
local mascot = Mascot.create(roblox.Instance.new("Frame"))
mascot.colors("Crew", "SolarKoi")
mascot.perch(-45, 0, 230)
mascot.update(0, 0, 1, 275)
local perch = mascot.position()
mascot.perch(0, 0.28, 275)
mascot.update(0, 0, 1, 275)
assert(mascot.position() == perch, "Starting the ascent preserves the live screen position")
mascot.update(0, 0.14, 1.14, 275)
local halfway = mascot.position()
assert(halfway.X > perch.X and halfway.Y > perch.Y, "Both axes glide toward the ascent stage")
mascot.perch(-45, 0.4, 230)
mascot.update(0, 0, 1.14, 275)
assert(mascot.position() == halfway, "Returning to the card preserves the live screen position")
mascot.destroy()
print("Mascot stage glides begin at the live X/Y position in both directions")
