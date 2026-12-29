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
		local function nextNumber(_self: any, low: number?, high: number?): number
			state = state * 48271 % 2147483647
			local first, last = low or 0, high or 1
			return first + (last - first) * state / 2147483647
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
local MascotSpectacle = load(node("src/client/MascotSpectacle"))
local SkyTakeover = load(node("src/client/SkyTakeover"))
local Config = load(node("src/shared/Config"))
local Kit = load(node("src/client/Spectacles/Kit"))
local Screen = load(node("src/client/Screen"))

local WING_SURFACES: { [string]: { idle: number, climb: number, layered: boolean? } } = {
	BoneDragon = { idle = 2, climb = 0 },
	Bumblebee = { idle = 2, climb = 6 },
	Dragonfly = { idle = 4, climb = 4 },
	GoldenEagle = { idle = 2, climb = 0, layered = true },
	Ladybug = { idle = 2, climb = 4 },
	Macaw = { idle = 2, climb = 0, layered = true },
	Monarch = { idle = 2, climb = 4 },
	Owl = { idle = 2, climb = 0, layered = true },
	PrismOwl = { idle = 2, climb = 0, layered = true },
	Stork = { idle = 2, climb = 0, layered = true },
}

local function countColors(colors: { [string]: boolean }): number
	local total = 0
	for _ in colors do
		total += 1
	end
	return total
end

local function assertWingShading(root: Instance, id: string, expected: number, layered: boolean?)
	local surfaces = 0
	for _, surface in root:GetDescendants() do
		if surface.Name ~= "WingSurface" then
			continue
		end
		surfaces += 1
		local palette: { [string]: boolean } = {}
		local widestPalette = 0
		for _, fill in surface:GetDescendants() do
			if not fill:IsA("Frame") then
				continue
			end
			local gradient = fill:FindFirstChildOfClass("UIGradient")
			if gradient then
				local row: { [string]: boolean } = {}
				local keys, alpha = gradient.Color.Keypoints, gradient.Transparency.Keypoints
				assert(#keys <= 20, id .. " has more than ten color runs in a wing scanline")
				for i, key in keys do
					if #keys ~= #alpha or alpha[i].Value < 1 then
						local hex = key.Value:ToHex():lower()
						palette[hex], row[hex] = true, true
					end
				end
				widestPalette = math.max(widestPalette, countColors(row))
			elseif fill.Name == "WingScanline" then
				palette[fill.BackgroundColor3:ToHex():lower()] = true
			end
		end
		assert(countColors(palette) > 3, id .. " has a wing with only three flat colors")
		if layered then
			assert(widestPalette >= 5 and palette["0b101b"], id .. " is missing its layered feather shading")
		end
	end
	assert(surfaces == expected, `{id} has {surfaces} wing surfaces, expected {expected}`)
end

local function visibleGui(root: any): number
	if root:IsA("GuiObject") and not root.Visible then
		return 0
	end
	if root.Name == "BalloonBundle" then
		return 61 -- every set counts the same (COST in Balloons.luau)
	end
	local count = if root:IsA("GuiObject") then 1 else 0
	for _, child in root:GetChildren() do
		count += visibleGui(child)
	end
	return count
end

local host = roblox.Instance.new("Frame")
local mascot = Mascot.create(host)
local rig = assert(host:FindFirstChild("Mascot"))
local stage = assert(rig:FindFirstChildWhichIsA("Frame"))
local stageBody = assert(stage:FindFirstChild("StageBody"))
local function assertBudget(id: string, pose: string)
	local reported = mascot.activeEffects()
	assert(visibleGui(rig) <= reported, id .. " undercounts visible geometry in " .. pose)
	-- Ascent launch effects (LaunchFx) draw on their own allowance, as in the round frame budget.
	assert(reported <= Kit.mascotLimit + Kit.launchLimit, id .. " exceeds the mascot budget in " .. pose)
end

for index, def in Config.Mascots do
	local start = (index - 1) * 2
	mascot.colors("Crew", def.id)
	mascot.update(0, 0, start, 260, nil, 0, 0)
	assertBudget(def.id, "IDLE")
	local wings = WING_SURFACES[def.id]
	if wings then
		assertWingShading(stageBody, def.id, wings.idle, wings.layered)
		assert(
			mascot.showcaseBounds(false) == mascot.showcaseBounds(true),
			def.id .. " changes showcase size"
		)
	end
	mascot.setCount(4, false, 4)
	mascot.emote("GG")
	for i = 1, 100 do
		local age = i / 60
		mascot.update(65, 1 / 60, start + age, 260, nil, age, 1)
		assertBudget(def.id, "CLIMB")
	end
	if wings then
		local back = assert(stage:FindFirstChild("SpectacleBack"))
		assertWingShading(back, def.id, wings.climb)
		assertWingShading(assert(stage:FindFirstChild("SpectacleFront")), def.id, 0)
		Screen.reduceMotion = true
		mascot.update(65, 1 / 60, start + 1.75, 260, true, 0.8, 1)
		assertBudget(def.id, "reduced-motion CLIMB")
		Screen.reduceMotion = false
	end
	local model = stageBody:FindFirstChildWhichIsA("Frame") :: any
	if def.id == "NoillirkPrime" then
		for _, name in { "Head", "LeftWing", "RightWing" } do
			assert(model:FindFirstChild(name), "Noillirk Prime is missing " .. name)
		end
		for i = 1, 10 do
			assert(model:FindFirstChild("Spine" .. i), "Noillirk Prime keeps all ten spine segments")
		end
		assert(mascot.showcaseBounds(false) == mascot.showcaseBounds(true))
		local ribbon = assert(stage:FindFirstChild("PrimeComet", true)) :: Frame
		Screen.reduceMotion = true
		mascot.update(65, 1 / 60, start + 1.75, 260, true, 0.8, 1)
		local frozen = ribbon.Position
		mascot.cancelFlight()
		mascot.update(65, 1 / 60, start + 1.75, 260, true, 0.8, 1)
		assert(
			ribbon.Position == frozen,
			"Prime's static ribbons use the frozen coil after a mid-climb toggle"
		)
		Screen.reduceMotion = false
	elseif def.id == "AstralSovereign" then
		for _, name in { "Torso", "Head", "Tail", "NearWing", "FarWing" } do
			assert(model:FindFirstChild(name), "Astral Sovereign is missing " .. name)
		end
		for _, name in { "NearTalon", "FarTalon", "NearPaw", "FarPaw" } do
			local upper = model:FindFirstChild(name .. "Upper")
			assert(upper and upper:FindFirstChild(name), "Astral Sovereign is missing articulated " .. name)
		end
		local halo = 0
		for _, child in model.Head:GetChildren() do
			if child.Name == "HaloStar" then
				halo += 1
			end
		end
		assert(halo == 3, "Three stars orbit the halo")
		assert(model.Tail:FindFirstChild("CometTail"), "The comet tail streams from the tuft")
	elseif def.id == "StarAngler" then
		local tip = model.IdleLure.LureTip
		local glow = assert(stage:FindFirstChild("LureGlow", true)) :: Frame
		local beam = assert(stage:FindFirstChild("LureBeam", true)) :: Frame
		local point = Kit.bodyAnchor(stageBody, tip, glow.Parent, roblox.Vector2.zero)()
		assert(model.IdleLure.Visible and glow.Position == roblox.UDim2.fromOffset(point.X, point.Y))
		assert(beam.Visible and beam:FindFirstChild("AnglerLightCone"))
	elseif def.id == "Phoenix" then
		local front = (stage:FindFirstChild("SpectacleFront") :: any):FindFirstChildWhichIsA("Frame")
		local pooled, active = 0, 0
		for _, child in front:GetChildren() do
			if child.Name == "PhoenixEmber" then
				pooled += 1
				active += if child.Visible then 1 else 0
			end
		end
		assert(
			pooled > 0 and pooled <= 16 and active == pooled,
			"The real flight rig uses its allocated ember pool"
		)
	end
end

local reference = roblox.Instance.new("Frame")
for _, id in { "NoillirkPrime", "AstralSovereign" } do
	mascot.colors("Crew", id)
	mascot.cancelFlight()
	local bounds = mascot.showcaseBounds(false, true)
	local scale = math.min(1.2, 331 / bounds.Width, 245 / bounds.Height)
	local center = 202 + 245 / 2 - (bounds.Min.Y + bounds.Max.Y) * scale / 2
	mascot.layout(scale, true)
	local zoom = assert(stage:FindFirstChildOfClass("UIScale")).Scale
	local stageOffset = roblox.Vector2.new(stage.Position.X.Offset, 0)
	local corners = {}
	for _, part in stageBody:GetDescendants() do
		if part:IsA("Frame") and part.Size.X.Offset > 0 and part.Size.Y.Offset > 0 then
			for _, x in { 0, part.Size.X.Offset } do
				for _, y in { 0, part.Size.Y.Offset } do
					table.insert(
						corners,
						Kit.bodyAnchor(stageBody, part, reference, roblox.Vector2.new(x, y))
					)
				end
			end
		end
	end
	assert(math.abs(bounds.Min.X + bounds.Max.X) <= 1, id .. " centers the Home art horizontally")
	for i = 1, 120 do
		mascot.update(0, 1 / 20, i / 20, center)
		local position = roblox.Vector2.new(375 / 2 + rig.Position.X.Offset, rig.Position.Y.Offset)
		for _, corner in corners do
			local pixel = position + (corner() * zoom + stageOffset) * scale
			assert(pixel.X >= 0 and pixel.X <= 375 and pixel.Y >= 202 and pixel.Y <= 447, id .. " fits Home")
		end
	end
end
mascot.layout(1)
reference:Destroy()

local owl, poseOwl = load(node("src/client/Mascots/Owl"))(stageBody)
poseOwl(0, "idle")
assert(not owl.Eyelids.Visible, "The static pose shows both pupils")
owl:Destroy()

-- A lower-rarity local flight shares a full Party frame with a separate takeover winner.
mascot.colors("Crew", "Monarch")
local age = 0.74
local now = #Config.Mascots * 2 + 1
mascot.update(65, 1 / 60, now, 260, nil, age, 1)
local skyHost = roblox.Instance.new("Frame")
local sky = SkyTakeover.create(skyHost, 2)
local skyRoot = skyHost:FindFirstChild("SkyTakeover") :: any
skyRoot.AbsoluteSize = roblox.Vector2.new(1607, 753)
skyRoot.AbsolutePosition = roblox.Vector2.zero
sky.play("NoillirkPrime", 1, roblox.Vector2.new(803.5, 260), nil, age)
sky.update(1 / 60)
local remoteAuras = Config.PartyCapacity - 1
local partyLimit = Kit.mascotLimit + Kit.launchLimit + SkyTakeover.activeLimit + remoteAuras
local budget = Kit.frameBudget(partyLimit)
assert(sky.activeCount() > 1 and visibleGui(skyRoot) <= sky.activeCount(), "The winner scene is active")
assert(budget.claim(mascot.activeEffects()) and budget.claim(sky.activeCount()))
for _ = 1, remoteAuras do
	assert(budget.claim(1), "Every other climber fits with both flights active")
end
assert(visibleGui(rig) + visibleGui(skyRoot) + remoteAuras <= partyLimit)

assert((MascotSpectacle.cycles(host, "Monarch") or 0) > 0)
mascot.cancelFlight()
assert(not (stage:FindFirstChild("SpectacleBack") :: any).Visible)
assert(not (stage:FindFirstChild("SpectacleFront") :: any).Visible)
assert(MascotSpectacle.cycles(host, "Monarch") == 0)
mascot.update(65, 1 / 60, now + 1, 260, nil, age, 1)
mascot.destroy()
assert(#host:GetChildren() == 0 and MascotSpectacle.cycles(host, "Monarch") == nil)
sky.destroy()
print("Mascot wing shading, IDLE and CLIMB budgets, full Party, cancellation and teardown passed")
