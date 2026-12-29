--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local listeners: { [Instance]: { [string]: () -> () } } = {}
local heartbeat: ((number) -> ())? = nil
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, property)
	return {
		Connect = function(_, callback)
			listeners[instance] = listeners[instance] or {}
			listeners[instance][property] = callback
		end,
	}
end)
roblox.implementProperty("Instance", "Destroying", function()
	return { Once = function() end }
end)

-- Load the client controllers with Roblox instances and virtual module paths.
local nodes: { [string]: any } = {}
local modules: { [string]: any } = {}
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
			GetService = function(_, service)
				if service == "RunService" then
					return {
						Heartbeat = {
							Connect = function(_, callback)
								heartbeat = callback
								return { Disconnect = function() end }
							end,
						},
					}
				elseif service == "TextService" then
					return {
						GetTextSize = function(_, value, size)
							return roblox.Vector2.new(utf8.len(value) * size * 0.65, size)
						end,
					}
				end
				local shared = node("src/shared")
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
				return {
					NextNumber = function(_, low: number?, high: number?)
						state = state * 48271 % 2147483647
						local a, b = low or 0, high or 1
						return a + (b - a) * state / 2147483647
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
local Ui = load(node("src/client/Ui"))
local make = Ui.make
Ui.make = function(class, props)
	local instance = make(class, props)
	if instance:IsA("GuiObject") then
		instance.AbsoluteSize = roblox.Vector2.zero
	end
	return instance
end
local Mascot = load(node("src/client/Mascot"))
local Banner = load(node("src/client/Banner"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Screen = load(node("src/client/Screen"))
local Vector2, Color3 = roblox.Vector2, roblox.Color3

local function frames(parent: Instance, name: string): { any }
	local result = {}
	for _, child in parent:GetDescendants() do
		if child:IsA("Frame") and child.Name == name then
			table.insert(result, child)
		end
	end
	return result
end

local function checkPixels(root: Instance)
	for _, child in root:GetDescendants() do
		if child:IsA("UIGradient") then
			assert(#child.Color.Keypoints <= 20 and #child.Transparency.Keypoints <= 20)
		elseif child:IsA("UICorner") then
			assert(child.CornerRadius.Scale < 0.5, "Pixel art uses stepped edges")
		end
	end
end

local host = roblox.Instance.new("Frame")
local mascot = Mascot.create(host)
local rig = assert(host:FindFirstChild("Mascot"))
local stage = assert(rig:FindFirstChildWhichIsA("Frame"))
local body = assert(stage:FindFirstChild("StageBody"))
local function update(at: number, climbing: boolean, dt: number?)
	mascot.update(if climbing then 400 else 0, dt or 1 / 60, at, 160, climbing)
	assert(mascot.activeEffects() <= Kit.mascotLimit)
end

mascot.colors("Crew", "MoonFisher")
assert(mascot.showcaseBounds(false) == mascot.showcaseBounds(true))
update(0, false, 0)
local model = assert(body:FindFirstChildWhichIsA("Frame"))
local moon = frames(model, "GoldenCrescent")[1]
local fisher = frames(model, "CapybaraFisher")[1]
local rod = frames(fisher, "FishingRod")[1]
local tip, hook = frames(model, "RodTip")[1], frames(model, "Lure")[1]
local cloud, stars = frames(model, "MoonCloud")[1], frames(model, "MoonStar")
local squint = frames(fisher, "Squint")[1]
local line = frames(model, "StarlightLine")
assert(#frames(model, "MoonCloud") == 3 and #stars == 8 and #line == 5)
assert(#frames(fisher, "RodPaw") == 1 and #frames(fisher, "RestingPaw") == 1)
assert(#frames(model, "GoldenCrescent") == 1 and #moon:GetChildren() >= 33)
assert(tip.Position.Y.Offset < -30 and hook.Position.Y.Offset > 20 and not squint.Visible)
local palette = {}
for _, section in { moon, fisher } do
	for _, child in section:GetDescendants() do
		if child:IsA("UIGradient") then
			for _, key in child.Color.Keypoints do
				palette[key.Value:ToHex():upper()] = true
			end
		end
	end
end
for _, color in { "FFF3B0", "FFD84D", "E0A82E", "8B82AF", "B88560", "77543F", "DBA77A" } do
	assert(palette[color], color .. " is visible in the golden moon or Capybara")
end
checkPixels(stage)

local cloudStart, starStart = cloud.Position, stars[1].BackgroundTransparency
local tugs: { number } = {}
local wasSquinting, pulledTaut, caughtStar = false, false, false
local count = Kit.guiCount(stage)
for i = 1, 26 * 60 do
	local t = i / 60
	update(t, true)
	if squint.Visible and not wasSquinting then
		table.insert(tugs, t)
	end
	wasSquinting = squint.Visible
	if rod.Rotation < -24 then
		assert(fisher.Position.Y.Offset < 0 and tip.Position.Y.Offset < -44 and hook.Position.Y.Offset < 23)
		local mid = (tip.Position.X.Offset + hook.Position.X.Offset) / 2
		pulledTaut = pulledTaut or math.abs(line[3].Position.X.Offset - mid) < 3
	end
	caughtStar = caughtStar or frames(stage, "StarCatch")[1].Visible
end
assert(#tugs >= 3 and tugs[1] >= 3 and tugs[1] <= 7.2)
for i = 2, #tugs do
	assert(tugs[i] - tugs[i - 1] >= 2.97 and tugs[i] - tugs[i - 1] <= 7.03)
end
assert(pulledTaut and caughtStar)
assert(cloud.Position ~= cloudStart and stars[1].BackgroundTransparency ~= starStart)
assert(Kit.guiCount(stage) == count, "Tugs reuse the staged GUI")
Screen.reduceMotion = true
update(27, true)
local frozen = { hook.Position, cloud.Position, stars[1].BackgroundTransparency }
update(34, true)
assert(
	hook.Position == frozen[1]
		and cloud.Position == frozen[2]
		and stars[1].BackgroundTransparency == frozen[3]
)
assert(not squint.Visible and not frames(stage, "StarCatch")[1].Visible and moon.Visible)
Screen.reduceMotion = false

mascot.colors("Crew", "StarAngler")
assert(model.Parent == nil and mascot.showcaseBounds(false) == mascot.showcaseBounds(true))
update(35, false, 0)
local idleLure = frames(body, "IdleLure")[1]
local lureTip = frames(idleLure, "LureTip")[1]
local halo = frames(stage, "LureHalo")[4]
local glow = frames(stage, "LureGlow")[1]
local beam = frames(stage, "LureBeam")[1]
local school = frames(stage, "AbyssFish")
local cones = frames(stage, "AnglerLightCone")
local lureStars = frames(stage, "LureStar")
local front = assert(stage:FindFirstChild("SpectacleFront")) :: any
assert(not front.Visible and #school == 4 and #cones == 13)
assert(#lureStars > 0)
assert(#frames(stage, "AnglerRod") + #frames(stage, "AnglerRodRim") + #frames(stage, "AnglerLineDot") == 0)
local frontAnchor = Kit.bodyAnchor(body, lureTip, glow.Parent, Vector2.zero)
local beamAnchor = Kit.bodyAnchor(body, lureTip, beam.Parent, Vector2.zero)
local bodyScale = idleLure.Parent:FindFirstChildOfClass("UIScale").Scale
update(35 + 1 / 60, true)
local firstLight = halo.BackgroundTransparency
local firstAngle = beam.Rotation
local tail = frames(school[2], "FishTail")[1]
local firstTail = tail.Rotation
local min, max, maxLight, minLight, brightestStar = 1, 0, 0, 1, 1
local fishCell: Frame? = nil
for _, child in school[2]:GetDescendants() do
	if child:IsA("Frame") and child:FindFirstChildOfClass("UIGradient") then
		fishCell = child
		break
	end
end
local cell = assert(fishCell)
count = Kit.guiCount(stage)
for i = 2, 200 do
	update(35 + i / 60, true)
	min, max = math.min(min, cell.BackgroundColor3.R), math.max(max, cell.BackgroundColor3.R)
	if i > 80 then
		maxLight = math.max(maxLight, halo.BackgroundTransparency)
		minLight = math.min(minLight, halo.BackgroundTransparency)
	end
	for _, star in lureStars do
		brightestStar = math.min(brightestStar, star.BackgroundTransparency)
	end
	local lampPoint, beamPoint = frontAnchor(), beamAnchor()
	assert(glow.Position == roblox.UDim2.fromOffset(lampPoint.X, lampPoint.Y), "The glow rides the stalk tip")
	assert(
		beam.Position == roblox.UDim2.fromOffset(beamPoint.X, beamPoint.Y),
		"Light starts on the stalk tip"
	)
	assert(idleLure.Visible and idleLure.Parent:FindFirstChildOfClass("UIScale").Scale == bodyScale)
end
assert(minLight + 0.2 < firstLight and maxLight - minLight > 0.15 and front.Visible)
assert(beam.Rotation ~= firstAngle and brightestStar < 0.6, "The cone sweeps and brightens nearby stars")
assert(tail.Rotation ~= firstTail and max - min > 0.2, "Passing through the beam illuminates a swimming fish")
assert(Kit.guiCount(stage) == count, "The abyss uses a fixed pool")
checkPixels(stage)

Screen.reduceMotion = true
update(39, true)
assert(halo.BackgroundTransparency < 0.7 and front.Visible)
for _, effect in school do
	assert(not effect.Visible)
end
assert(not beam.Visible)
local restingGlow = glow.Position
update(40, true)
assert(glow.Position == restingGlow, "Reduce Motion keeps the lure glow steady")
Screen.reduceMotion = false
for i = 1, 120 do
	update(39 + i / 60, false)
end
assert(not front.Visible and idleLure.Visible)
mascot.destroy()
assert(#host:GetChildren() == 0)
print("Moon Fisher crescent, Capybara, seeded tugs and Star Angler lure, fish and motion budgets passed")

local reference = roblox.Instance.new("Frame")
local features = {
	HotAirBalloon = "PixelSun",
	StarAngler = "BannerLantern",
	MoonFisher = "GoldenCrescent",
}
for id, name in features do
	local plate = Banner.create(host, id, "LongNavigatorUsername")
	local art, rarity = plate.Art, plate.Rarity
	local badge = plate.Badge
	local holder = assert(badge:FindFirstChildWhichIsA("Frame"))
	local icon = assert(holder:FindFirstChildWhichIsA("Frame"))
	local label = assert(plate:FindFirstChild("Name"):FindFirstChildWhichIsA("TextLabel"))
	assert(#frames(plate, name) >= 1)
	checkPixels(plate)
	if id == "StarAngler" then
		assert(#frames(art, "BannerFish") == 3 and #frames(art, "BannerStar") == 15)
	elseif id == "MoonFisher" then
		assert(#frames(badge, "CapybaraFisher") == 1 and #frames(art, "PixelCloud") == 4)
	end
	if id == "HotAirBalloon" then
		assert(label.TextColor3.R < 0.2, "Daylight banners use dark usernames")
	else
		assert(label.TextColor3.R > 0.85, "Night banners use light usernames")
	end
	for _, width in { 145, 370 } do
		plate.AbsoluteSize = Vector2.new(width, 40)
		listeners[plate].AbsoluteSize()
		rarity.Text = "1205 km"
		listeners[rarity].Text()
		local left = rarity.Position.X.Scale * width + rarity.Position.X.Offset
		local right = left + rarity.Size.X.Scale * width + rarity.Size.X.Offset
		assert(left >= 48 and right <= width and rarity.TextScaled and not rarity.TextWrapped)
	end
	for _, cell in icon:GetDescendants() do
		if cell:IsA("Frame") and cell.Visible and cell.BackgroundTransparency < 1 then
			for _, x in { 0, cell.Size.X.Offset } do
				for _, y in { 0, cell.Size.Y.Offset } do
					local pos = Kit.bodyAnchor(holder, cell, reference, Vector2.new(x, y))()
					local px, py = pos.X + 22, pos.Y + holder.Position.Y.Scale * 40
					assert(px >= 0 and px <= 44 and py >= 0 and py <= 40, id .. " badge fits its slot")
				end
			end
		end
	end
	local scene = frames(art, if id == "StarAngler" then "BannerFish" else "PixelCloud")[1]
	local start = scene.Position
	assert(heartbeat)(0.7)
	assert(scene.Position ~= start, "Scenery animates in the banner")
	Screen.reduceMotion = true
	local current = scene.Position
	assert(heartbeat)(0.7)
	assert(scene.Position == current, "Reduce Motion holds the banner art steady")
	Screen.reduceMotion = false
end
reference:Destroy()
host:Destroy()
print("Hot-Air Balloon, Star Angler and Moon Fisher pixel banners passed")
