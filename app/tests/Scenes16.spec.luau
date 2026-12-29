--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local modules: { [string]: any } =
	{ Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any }
local shared = { Theme = "Theme", AltitudeCurve = "AltitudeCurve" }
local client = {
	Ui = "Ui",
	Screen = "Screen",
	Sounds = "Sounds",
	World = { Art = "Art" },
	Mascots = { Pixel = "Pixel" },
	Spectacles = { Kit = "Kit" },
}

local function loadModule(name: string, path: string, parent: any?)
	local env: { [string]: any } = table.clone(roblox)
	env.script = { Parent = parent or client }
	env.require = function(id: string)
		return assert(modules[id], id)
	end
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
		new = function(seed: number)
			local state = seed
			local function nextNumber(_self: any, low: number?, high: number?)
				local a, b = low or 0, high or 1
				state = state * 48271 % 2147483647
				return a + (b - a) * state / 2147483647
			end
			return {
				NextNumber = nextNumber,
				NextInteger = function(self: any, low: number, high: number)
					return math.floor(nextNumber(self, low, high + 1))
				end,
			}
		end,
	}
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
end

loadModule("Theme", "src/shared/Theme.luau")
loadModule("AltitudeCurve", "src/shared/AltitudeCurve.luau")
loadModule("Ui", "src/client/Ui.luau")
loadModule("Screen", "src/client/Screen.luau")
loadModule("Bands", "src/client/World/Bands.luau")
loadModule("Art", "src/client/World/Art.luau", { Bands = "Bands" })
loadModule("Pixel", "src/client/Mascots/Pixel.luau", { Parent = client })
loadModule("Kit", "src/client/Spectacles/Kit.luau", { Parent = client })
loadModule("SkyTakeover", "src/client/SkyTakeover.luau")

local function named(root: any, name: string): { any }
	local matches = {}
	for _, node in root:GetDescendants() do
		if node.Name == name then
			table.insert(matches, node)
		end
	end
	return matches
end

local Kit, Screen, SkyTakeover = modules.Kit, modules.Screen, modules.SkyTakeover
local host = roblox.Instance.new("Frame")
local sky = SkyTakeover.create(host, 2)
local root = host:FindFirstChild("SkyTakeover") :: any
root.AbsolutePosition = roblox.Vector2.zero
for _, width in { 375, 1600 } do
	root.AbsoluteSize = roblox.Vector2.new(width, 650)
	local anchor = roblox.Vector2.new(width / 2, 325)
	local function seek(id: string, seconds: number)
		sky.play(id, 1, anchor, nil, seconds)
		sky.update(1 / 60)
	end

	-- Prime's night is stars only: no cloud banks or curling waves stay standing on screen.
	local prime = "NoillirkPrime"
	seek(prime, 0)
	local night = root:FindFirstChild(prime) :: any
	assert(night.BackgroundColor3 == roblox.Color3.fromHex("#090D26") and night.BackgroundTransparency < 0.1)
	local stars = named(night, "PrimeStar")
	assert(#stars == 15 and #night:GetChildren() == #stars, "Prime's sky holds only its stars")
	for _, name in { "BackPuffs", "MiddlePuffs", "FrontPuffs", "CloudWave" } do
		assert(#named(night, name) == 0, name .. " is gone from Prime's sky")
	end
	local allocated = sky.activeCount()
	assert(allocated == Kit.guiCount(root) + 1 and allocated <= SkyTakeover.activeLimit)
	local fade = stars[1].BackgroundTransparency
	seek(prime, 5)
	assert(stars[1].BackgroundTransparency ~= fade, "Prime's stars twinkle")

	Screen.reduceMotion = true
	seek(prime, 22)
	local stillFade = stars[1].BackgroundTransparency
	seek(prime, 90)
	assert(stars[1].BackgroundTransparency == stillFade and Kit.guiCount(root) + 1 == allocated)
	Screen.reduceMotion = false

	local astral = "AstralSovereign"
	seek(astral, 0)
	local canvas = root:FindFirstChild(astral) :: any
	assert(night.Parent == nil and stars[1].Parent == nil, "Switching releases Prime's scene")
	assert(canvas.BackgroundTransparency == 0 and canvas.BackgroundColor3 == roblox.Color3.fromHex("#05070D"))
	assert(not canvas:FindFirstChild("NebulaMist", true) and not canvas:FindFirstChild("NebulaClouds", true))
	local astralStars = named(canvas, "SkyStar")
	assert(#astralStars >= 25 and #astralStars <= 35 and #canvas:GetChildren() == #astralStars)
	local quadrants = { 0, 0, 0, 0 }
	local crosses = 0
	for _, star in astralStars do
		assert(star.Size.X.Offset >= 1 and star.Size.X.Offset <= 3)
		local vertical = star:FindFirstChildWhichIsA("Frame")
		if vertical then
			crosses += 1
			assert(star.Size.Y.Offset == 1 and vertical.Size.X.Offset == 1 and vertical.Size.Y.Offset == 3)
		else
			assert(star.Size.X == star.Size.Y)
		end
		local quadrant = 1
			+ (if star.Position.X.Scale >= 0.5 then 1 else 0)
			+ (if star.Position.Y.Scale >= 0.5 then 2 else 0)
		quadrants[quadrant] += 1
	end
	assert(crosses >= 2 and crosses <= 5 and math.min(table.unpack(quadrants)) >= 5)
	local point = astralStars[1]
	local initialFade, initialPosition = point.BackgroundTransparency, point.Position
	seek(astral, 2.3)
	assert(point.Position == initialPosition and point.BackgroundTransparency ~= initialFade)
	local astralCount = sky.activeCount()
	assert(astralCount == Kit.guiCount(root) + 1 and astralCount <= SkyTakeover.activeLimit)
	Screen.reduceMotion = true
	seek(astral, 20)
	seek(astral, 90)
	assert(point.BackgroundTransparency == initialFade and point.Position == initialPosition)
	Screen.reduceMotion = false
	sky.reset()
	assert(canvas.Parent == nil and point.Parent == nil and #root:GetChildren() == 0)
end
sky.destroy()

local stage = roblox.Instance.new("Frame") :: any
local shopSky = SkyTakeover.create(host, 2, stage)
local shopRoot = host:FindFirstChild("SkyTakeover") :: any
shopRoot.AbsolutePosition = roblox.Vector2.new(4, 8)
shopRoot.AbsoluteSize = roblox.Vector2.new(375, 667)
stage.AbsolutePosition = shopRoot.AbsolutePosition + roblox.Vector2.new(12, 122)
stage.AbsoluteSize = roblox.Vector2.new(139, 369)
Screen.reduceMotion = true
local anchor = stage.AbsolutePosition + roblox.Vector2.new(70, 150)
for _, id in { "AstralSovereign", "NoillirkPrime" } do
	shopSky.play(id, 1, anchor)
	shopSky.update(0)
	local scene = assert(shopRoot:FindFirstChild(id))
	assert(scene.Visible and scene.GroupTransparency == 0, id .. " shows its full backdrop immediately")
end
-- The Shop CLIMB backdrop for Prime is the same cloudless night.
local prime = shopRoot.NoillirkPrime
assert(#named(prime, "PrimeStar") == 15 and #prime:GetChildren() == 15)
assert(#named(prime, "CloudWave") == 0 and not prime:FindFirstChild("FrontPuffs"))
shopSky.destroy()
Screen.reduceMotion = false
assert(#host:GetChildren() == 0)
print("Prime starlit night (no cloud sea), Astral stars, Reduce Motion and scene pooling passed")
