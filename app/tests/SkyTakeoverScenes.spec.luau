--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

-- Run the real recipes against Roblox instances. Lune needs the module paths, services
-- and viewport coordinates supplied by the test since there is no running DataModel.
local modules: { [string]: any } =
	{ Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any }
local paths = {
	Ui = "Ui",
	Screen = "Screen",
	Sounds = "Sounds",
	Bands = "Bands",
	World = { Art = "Art" },
	Mascots = { Pixel = "Pixel" },
	Spectacles = { Kit = "Kit" },
}
local function load(name: string, path: string)
	local env: { [string]: any } = table.clone(roblox)
	env.script = {
		Parent = if name == "Kit"
				or name == "Phoenix"
				or name == "Pixel"
			then { Parent = paths, Kit = "Kit" }
			else paths,
	}
	local shared = { Theme = "Theme", AltitudeCurve = "AltitudeCurve" }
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
	env.require = function(id: string)
		return assert(modules[id], id)
	end
	env.Random = {
		new = function(seed: number)
			local state = seed
			local function nextNumber(_self: any, low: number?, high: number?)
				local a, b = low or 0, high or 1
				state = state * 48271 % 2147483647
				return a + (b - a) * (state / 2147483647)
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

load("Theme", "src/shared/Theme.luau")
load("AltitudeCurve", "src/shared/AltitudeCurve.luau")
load("Ui", "src/client/Ui.luau")
load("Screen", "src/client/Screen.luau")
load("Bands", "src/client/World/Bands.luau")
load("Art", "src/client/World/Art.luau")
load("Pixel", "src/client/Mascots/Pixel.luau")
load("Kit", "src/client/Spectacles/Kit.luau")
load("Phoenix", "src/client/Spectacles/Phoenix.luau")
load("SkyTakeover", "src/client/SkyTakeover.luau")

local SkyTakeover, Kit, Screen = modules.SkyTakeover, modules.Kit, modules.Screen
local host = roblox.Instance.new("Frame")
local sky = SkyTakeover.create(host, 2)
local root = host:FindFirstChild("SkyTakeover") :: any
root.AbsolutePosition = roblox.Vector2.new(9, 15)
local profile = {
	{ "Phoenix", "EmberTint" },
	{ "SkyWhale" },
	{ "SkyDragon" },
	{ "CometGecko" },
	{ "MoonFisher" },
	{ "VoidCore", "EventHorizon" },
	{ "BoneDragon" },
	{ "StarAngler" },
	{ "RedBalloon" },
	{ "NoillirkPrime", "FrontPuffs" },
	{ "AstralSovereign", "SkyStar" },
	{ "TungTungSahur", "ComicBurst" },
}
local anchored = { VoidCore = true }

local function named(parent: any, name: string): { any }
	local found = {}
	for _, child in parent:GetChildren() do
		if child.Name == name then
			table.insert(found, child)
		end
	end
	return found
end

local function assertEmbers(embers: { any }, width: number?, height: number?)
	local bright, tongues = 0, 0
	for _, ember in embers do
		local x, y = ember.Size.X.Offset, ember.Size.Y.Offset
		assert(x >= 3 and y >= 3 and x <= 9 and y <= 9, "Embers use 3 to 9 pixel silhouettes")
		if y == x * 2 then
			tongues += 1
		end
		if ember.BackgroundTransparency < 0.4 then
			bright += 1
		end
		if width and height then
			assert(ember.Position.X.Offset >= 0 and ember.Position.X.Offset <= width)
			assert(ember.Position.Y.Offset >= 0 and ember.Position.Y.Offset <= height)
		end
	end
	assert(bright >= #embers * 0.65 and tongues >= #embers / 2, "The field reads as bright fire")
end

local previousCanvas: any
for _, width in { 375, 1607 } do
	root.AbsoluteSize = roblox.Vector2.new(width, 650)
	local anchor = roblox.Vector2.new(width * 0.32, 240)
	local localAnchor = anchor - root.AbsolutePosition
	local position = roblox.UDim2.fromOffset(math.round(localAnchor.X), math.round(localAnchor.Y))
	for _, entry in profile do
		local id = entry[1]
		assert(SkyTakeover.supports(id), id .. " has a scene")
		sky.play(id, 1, anchor, 1.23, 0.64)
		sky.update(1 / 60)
		local canvas = root:FindFirstChild(id) :: any
		assert(canvas and canvas.Visible and not canvas.Interactable, id .. " renders behind controls")
		if previousCanvas then
			assert(previousCanvas.Parent == nil, "Changing scenes releases the previous canvas")
		end
		previousCanvas = canvas
		local allocated = Kit.guiCount(root) + 1
		assert(
			sky.activeCount() == allocated
				and allocated <= SkyTakeover.limitFor(id)
				and #root:GetChildren() == 1,
			id .. " fits the pool"
		)
		if anchored[id] then
			assert(canvas:FindFirstChild(entry[2]).Position == position, id .. " follows the mascot anchor")
		end
		local moving: { any } = {}
		if id == "Phoenix" then
			moving = named(canvas, "PhoenixEmber")
			assert(
				#moving == 24 and #named(canvas, "EmberRay") == 6,
				"The screen has a bounded ember field and warm rays"
			)
			assert(canvas.EmberTint.Size == roblox.UDim2.fromScale(1, 1), "The tint spans the screen")
			assertEmbers(moving, width, 650)
			local positions, transparency = {}, canvas.EmberTint.BackgroundTransparency
			for i, ember in moving do
				positions[i] = ember.Position
				assert(ember.Visible and ember.BackgroundTransparency < 1)
			end
			sky.play(id, 1, anchor, 1.41, 0.73)
			sky.update(1 / 60)
			local rose = 0
			for i, ember in moving do
				if ember.Position.Y.Offset < positions[i].Y.Offset then
					rose += 1
				end
			end
			assert(rose > #moving / 2 and canvas.EmberTint.BackgroundTransparency ~= transparency)
		elseif id == "SkyDragon" then
			local segments = named(canvas, "DragonRibbon")
			assert(#segments == 60)
			local beforeWrap = (1 - 0.5 / 4) / (0.42 * 0.45)
			for _, offset in { -0.008, 0.008 } do
				sky.play(id, 1, anchor, 2.4, beforeWrap + offset)
				sky.update(1 / 60)
				for i = 1, 15 do
					assert(segments[i].BackgroundTransparency > 0.99, "The first ribbon recycles fully faded")
				end
				assert(segments[23].BackgroundTransparency < 0.5, "Other ribbons remain visible")
			end
		elseif id == "MoonFisher" then
			assert(canvas.BackgroundColor3 == roblox.Color3.fromHex("#090D24"))
			assert(math.abs(canvas.BackgroundTransparency - 0.18) < 0.01)
			assert(not canvas:FindFirstChild("NightCrescent", true), "The crescent lives on the mascot")
			local crosses = 0
			for _, point in named(canvas, "SkyStar") do
				if #point:GetChildren() > 0 then
					crosses += 1
				end
			end
			assert(
				crosses == 18 and #named(canvas, "ConstellationEdge") == 12,
				"Moon Fisher owns the full night sky"
			)
		elseif id == "StarAngler" then
			local field = canvas.AbyssStars
			local gradient = canvas:FindFirstChildWhichIsA("Frame"):FindFirstChildOfClass("UIGradient")
			local colors = gradient.Color.Keypoints
			assert(colors[1].Value == roblox.Color3.fromHex("#030712"))
			assert(colors[#colors].Value == roblox.Color3.fromHex("#0B1A3A"))
			assert(canvas:FindFirstChildWhichIsA("Frame").Size == roblox.UDim2.fromScale(1, 1))
			assert(field.Size == roblox.UDim2.fromScale(1, 1) and #named(field, "SkyStar") == 30)
			for _, node in canvas:GetDescendants() do
				assert(not node:IsA("UICorner"), "Abyss scenery uses pixel silhouettes")
			end
			local point = field.SkyStar
			local fade = point.BackgroundTransparency
			sky.play(id, 1, anchor, 1.41, 0.98)
			sky.update(1 / 60)
			assert(point.BackgroundTransparency ~= fade, "Stars twinkle during the climb")
		elseif id == "VoidCore" then
			local left, right = canvas.PlasmaLeft, canvas.PlasmaRight
			assert(math.abs(canvas.BackgroundTransparency - 0.08) < 0.01, "The backdrop covers the world")
			assert(canvas.EventHorizon.Size.X == canvas.EventHorizon.Size.Y, "The horizon stays round")
			local first, last = math.huge, -math.huge
			local widest = 0
			local rings: { [string]: boolean } = {}
			for _, child in canvas:GetChildren() do
				if child.Name == "AccretionBand" then
					first = math.min(first, child.Position.Y.Offset - child.Size.Y.Offset / 2)
					last = math.max(last, child.Position.Y.Offset + child.Size.Y.Offset / 2)
					widest = math.max(widest, child.Size.X.Offset)
				elseif child.Name:match("^LensingRing") then
					rings[child.Name] = true
					assert(child.BackgroundTransparency <= 0.4, "Lensing dots remain visible")
				end
			end
			assert(math.abs((last - first) / widest - 1.6) < 0.06, "The accretion bands make a tall oval")
			local oldHeight = math.clamp(math.min(width, 650) * 0.43, 116, 278)
			assert((last - first) / oldHeight >= 1.25 and (last - first) / oldHeight <= 1.35)
			for i = 1, 4 do
				assert(rings[`LensingRing{i}`], "The scene has four dotted ellipses")
			end
			local arcs = named(canvas, "GravityArc")
			assert(#arcs == 32, "Every gravity filament has eight segments")
			for i = 1, #arcs, 8 do
				local a, b, c = arcs[i], arcs[i + 4], arcs[i + 7]
				assert(math.abs(a.Rotation - b.Rotation) > 20 and math.abs(b.Rotation - c.Rotation) > 9)
			end
			assert(
				left.Position.Y == position.Y and right.Position.Y == position.Y,
				"Plasma goes through the horizon"
			)
			assert(left.Position.X.Offset - left.Size.X.Offset / 2 <= 0, "Plasma reaches the left edge")
			assert(
				right.Position.X.Offset + right.Size.X.Offset / 2 >= width,
				"Plasma reaches the right edge"
			)
			local controlsTop = anchor.Y + 104
			sky.play(id, 1, anchor, 1.23, 0.64, nil, controlsTop)
			sky.update(1 / 60)
			for _, band in named(canvas, "AccretionBand") do
				local bandBottom = root.AbsolutePosition.Y + band.Position.Y.Offset + band.Size.Y.Offset / 2
				assert(bandBottom <= controlsTop - 16, "The oval clears the Shop stage controls by 16 pixels")
			end
			Screen.reduceMotion = true
			sky.update(1 / 60)
			local horizonSize = canvas.EventHorizon.Size
			sky.play(id, 1, anchor, 1.23, 0.64, nil, controlsTop - 36)
			sky.update(1 / 60)
			assert(
				canvas.EventHorizon.Size.Y.Offset < horizonSize.Y.Offset,
				"Static scenes follow HUD relayout"
			)
			Screen.reduceMotion = false
			sky.play(id, 1, anchor, 1.23, 0.64)
			sky.update(1 / 60)
		elseif id == "NoillirkPrime" then
			assert(#named(canvas, "PrimeStar") == 15 and #named(canvas, "CloudWave") == 0)
		elseif id == "AstralSovereign" then
			assert(
				canvas.BackgroundTransparency == 0
					and canvas.BackgroundColor3 == roblox.Color3.fromHex("#05070D")
			)
		elseif id == "TungTungSahur" then
			-- The pixel starburst lives for about 0.65 s after the strike; sample just after contact.
			sky.play(id, 1, anchor, Kit.tungStrikePhase + 0.1, 0.64)
			sky.update(1 / 60)
			assert(
				canvas.ComicBurst.Visible and canvas.BomberCroc.Rotation ~= 0,
				"The strike sends the incoming prop spinning"
			)
			assert(#canvas.SneakerShark:GetChildren() > 1, "Props use visible pixel runs")
			local impact = anchor + roblox.Vector2.new(30, -12)
			sky.play(id, 1, anchor, Kit.tungStrikePhase, 0.32, impact)
			sky.update(1 / 60)
			local point = impact - root.AbsolutePosition
			assert(
				canvas.SneakerShark.Position
					== roblox.UDim2.fromOffset(math.round(point.X), math.round(point.Y)),
				"The prop reaches the animated bat on the strike"
			)
		end

		Screen.reduceMotion = true
		sky.update(1 / 60)
		assert(Kit.guiCount(root) + 1 == allocated, "Updates reuse the prepared GUI")
		if #moving > 0 then
			assert(sky.activeCount() == allocated - #moving, id .. " accounts for hidden motion")
		end
		if id == "StarAngler" then
			assert(
				not canvas.AbyssStars.Visible and sky.activeCount() == 3,
				"Reduce Motion holds the abyss tint"
			)
		end
		for _, effect in moving do
			assert(not effect.Visible, id .. " hides moving particles in Reduce Motion")
		end
		if id == "TungTungSahur" then
			assert(not canvas.ComicBurst.Visible, "Reduce Motion suppresses impact pulses")
		end
		if entry[2] then
			local feature = canvas:FindFirstChild(entry[2])
			local frozenSize, frozenPosition = feature.Size, feature.Position
			sky.play(id, 1, anchor, 3.8, 2.64)
			sky.update(1 / 60)
			assert(
				feature.Size == frozenSize and feature.Position == frozenPosition,
				id .. " holds a static pose"
			)
		end
		Screen.reduceMotion = false
		sky.stop()
		if id == "StarAngler" then
			sky.update(1.2)
		end
		assert(not canvas.Visible and sky.activeCount() == 1, id .. " hides on exit")
	end
end

-- Shop repeatedly calls stop while IDLE. The repeated calls leave the fade in progress.
local anchor = roblox.Vector2.new(180, 210)
sky.play("StarAngler", 1, anchor)
sky.update(1 / 60)
local abyss = root:FindFirstChild("StarAngler") :: any
local first = abyss.GroupTransparency
assert(abyss.Visible and first > 0.85, "The abyss starts faint")
for _ = 1, 60 do
	sky.update(1 / 60)
end
assert(abyss.GroupTransparency < 0.02, "The abyss reaches full darkness in about a second")
sky.stop()
sky.update(0.2)
assert(abyss.Visible and abyss.GroupTransparency > 0.5, "The abyss fades on stop")
for _ = 1, 60 do
	sky.stop()
	sky.update(1 / 60)
end
assert(not abyss.Visible and sky.activeCount() == 1, "The released sky clears its active budget")
sky.play("StarAngler", 1, anchor)
sky.update(0.2)
sky.stop()
sky.prepare("MoonFisher")
assert(abyss.Parent == nil and #root:GetChildren() == 1, "Changing selection releases the fading sky")

-- Selection changes to an ordinary mascot and Shop close have no follow-up scene update.
sky.play("StarAngler", 1, anchor)
sky.update(0.2)
abyss = root:FindFirstChild("StarAngler")
assert(abyss and abyss.Visible)
sky.reset()
sky.reset()
assert(abyss.Parent == nil and #root:GetChildren() == 0, "Reset releases the abyss before the next frame")
sky.update(1 / 60)
assert(sky.activeCount() == 1)
sky.play("StarAngler", 1, anchor)
sky.update(1 / 60)
local reopened = root:FindFirstChild("StarAngler") :: any
assert(reopened and reopened.Visible and reopened.GroupTransparency > 0.85, "Reopening starts a fresh fade")
sky.reset()

local physics = roblox.Instance.new("Frame")
local back, front = Kit.group(physics, 0, 0), Kit.group(physics, 0, 0)
local ctx = {
	back = back,
	front = front,
	def = {},
	rank = 4,
	trail = {},
	reduceMotion = function()
		return Screen.reduceMotion
	end,
	state = "sustain",
	phase = 0.25,
	power = 1,
	prep = 0,
	brake = 0,
}
local kit, stepParticles, _, finish, activeParticles = Kit.new(ctx)
local attached = modules.Phoenix(kit, ctx)
assert(#named(front, "PhoenixEmber") == 0, "Attached embers wait for the combined mascot budget")
finish(16)
local attachedEmbers = named(front, "PhoenixEmber")
attached.step(0, 0, 1)
stepParticles(1 / 60, 1 / 60, true)
assert(#attachedEmbers == 16 and activeParticles() == 16, "Phoenix has 40 pooled embers across both layers")
assertEmbers(attachedEmbers)
assert(attachedEmbers[1].Position.X.Offset ~= attachedEmbers[2].Position.X.Offset, "Embers leave both wings")
stepParticles(0, 0, false)
assert(activeParticles() == 0)
for _, ember in attachedEmbers do
	assert(not ember.Visible, "Disabling the attached stream clears its particles")
end
physics:Destroy()

assert(not SkyTakeover.supports("Capybara"), "A grounded winner has no background scene")
assert(Kit.guiCount(root) <= SkyTakeover.maxLimit(), "The retained pool stays bounded")
sky.destroy()
assert(#host:GetChildren() == 0, "The takeover root is destroyed with its pool")
print("Sky takeover scene anchors, motion and budgets passed")
