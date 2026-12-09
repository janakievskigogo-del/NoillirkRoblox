--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local WIDTH, HEIGHT = 1080, 720
local WORLD_MODULES = {
	"AirRush",
	"SpeedStrikes",
	"CloudStream",
	"Planes",
	"Weather",
	"WorldAnimator",
	"UpperSky",
	"Scenery",
	"Gates",
}
local function absoluteSize(gui: GuiObject): Vector2
	local parent = gui.Parent
	local available = if parent and parent:IsA("GuiObject")
		then absoluteSize(parent)
		else roblox.Vector2.new(WIDTH, HEIGHT)
	local size = gui.Size
	return roblox.Vector2.new(
		size.X.Scale * available.X + size.X.Offset,
		size.Y.Scale * available.Y + size.Y.Offset
	)
end

local random = {}
function random.new(seed: number?)
	local state = seed or 8141
	local function nextNumber(_self: any, low: number?, high: number?): number
		state = state * 16807 % 2147483647
		local min, max = low or 0, high or 1
		return min + state / 2147483647 * (max - min)
	end
	return {
		NextNumber = nextNumber,
		NextInteger = function(self: any, low: number, high: number): number
			return math.floor(nextNumber(self, low, high + 1))
		end,
	}
end

local worldScript: { [string]: any } = {}
worldScript.Art, worldScript.Bands, worldScript.SceneArt = "Art", "Bands", "SceneArt"
for _, name in WORLD_MODULES do
	worldScript[name] = name
end
local shared = { Config = "Config", Theme = "Theme", AltitudeCurve = "AltitudeCurve" }
local client = {
	World = worldScript,
	Screen = "Screen",
	Ui = "Ui",
	Sounds = "Sounds",
	Spectacles = { Kit = "Kit" },
	Mascots = { Pixel = "Pixel" },
}
worldScript.Parent = client
local now = 0
local render: ((number) -> ())? = nil
local services: { [string]: any } = {
	ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function()
			return shared
		end,
	},
	GuiService = {
		GetGuiInset = function()
			return roblox.Vector2.new(0, 58), roblox.Vector2.new(0, 0)
		end,
	},
	UserInputService = {},
	RunService = {
		RenderStepped = {
			Connect = function(_, callback: (number) -> ())
				assert(render == nil, "The World uses one render connection")
				render = callback
				return {
					Disconnect = function()
						render = nil
					end,
				}
			end,
		},
	},
}
local modules: { [string]: any } = { Sounds = {} }
local function load(name: string, path: string, scriptNode: any)
	local environment: { [string]: any } = table.clone(roblox)
	environment.script = scriptNode
	environment.Random = random
	environment.workspace = {
		GetServerTimeNow = function()
			return now
		end,
	}
	environment.game = {
		GetService = function(_, service: string)
			return assert(services[service], service)
		end,
	}
	environment.require = function(id: string)
		return assert(modules[id], id)
	end
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = environment })()
end

for _, name in { "Config", "Theme", "AltitudeCurve" } do
	load(name, "src/shared/" .. name .. ".luau", { Parent = shared })
end
for _, name in { "Ui", "Screen" } do
	load(name, "src/client/" .. name .. ".luau", { Parent = client })
end
load("Art", "src/client/World/Art.luau", { Parent = worldScript })
load("Bands", "src/client/World/Bands.luau", { Parent = worldScript })
load("SceneArt", "src/client/World/SceneArt.luau", { Parent = worldScript })
load("Pixel", "src/client/Mascots/Pixel.luau", { Parent = { Parent = client } })
load("Kit", "src/client/Spectacles/Kit.luau", { Parent = { Parent = client } })
for _, name in WORLD_MODULES do
	load(name, "src/client/World/" .. name .. ".luau", { Parent = worldScript })
end
load("World", "src/client/World/init.luau", worldScript)

local World, Kit, Config, Screen = modules.World, modules.Kit, modules.Config, modules.Screen
local function step(dt: number)
	now += dt
	assert(render, "A world render callback is connected")(dt)
end
local parent = roblox.Instance.new("Frame")
parent.Size = roblox.UDim2.fromOffset(WIDTH, HEIGHT)
local world = World.create(parent, function() end)
world.layout(300, HEIGHT, 90, true)
for _, gui in world.layer:GetDescendants() do
	if gui:IsA("GuiObject") then
		(gui :: any).AbsoluteSize = absoluteSize(gui)
	end
end
-- The first frame pools every scenery copy for this viewport; later frames must create nothing.
step(0)
local total = Kit.guiCount(world.layer)
local effectPools = 0
for _, name in { "Weather", "CloudStream", "AirRush" } do
	effectPools += 1 + Kit.guiCount(assert(world.layer:FindFirstChild(name)))
end
assert(effectPools == 434, "Weather (snow only), cloud and rush keep fixed pools")
assert(total - effectPools < 400, "World budget beyond the existing effect pools")
print(`World GUI descendants: 9543 -> {total} ({effectPools} in existing effect pools)`)

local scenery = assert(world.layer:FindFirstChild("Scenery")) :: Frame
local SceneArt = modules.SceneArt
local planesFolder = assert(scenery:FindFirstChild("Planes"), "Scenery has a plane layer") :: Frame
local sky = assert(scenery:FindFirstChild("Sky"), "Scenery has a sky gradient") :: Frame
assert(sky:FindFirstChildOfClass("UIGradient"), "The sky is a gradient, not a picture")
local RETIRED = {
	"rbxassetid://113051248905873",
	"rbxassetid://75244248373533",
	"rbxassetid://107115471520666",
	"rbxassetid://72974284047010",
	"rbxassetid://135483645422338",
}
local function images(): { ImageLabel }
	local list = {}
	for _, node in scenery:GetDescendants() do
		if node:IsA("ImageLabel") then
			table.insert(list, node)
		end
	end
	return list
end
local function visibleImages(): number
	local count = 0
	for _, node in planesFolder:GetChildren() do
		if node:IsA("ImageLabel") and node.Visible and node.ImageTransparency < 1 then
			count += 1
		end
	end
	return count
end
local function shown(name: string): boolean
	for _, node in planesFolder:GetChildren() do
		if node.Name == name and (node :: ImageLabel).Visible and (node :: ImageLabel).ImageTransparency < 1 then
			return true
		end
	end
	return false
end
local function firstShown(name: string): ImageLabel
	for _, node in planesFolder:GetChildren() do
		if node.Name == name and (node :: ImageLabel).Visible then
			return node :: ImageLabel
		end
	end
	error(`{name} is not shown`)
end
local function effectsShown(name: string): number
	local count = 0
	for _, node in (assert(scenery:FindFirstChild("Effects")) :: Frame):GetChildren() do
		if node.Name == name and (node :: Frame).Visible then
			count += 1
		end
	end
	return count
end

local function sceneryBudget()
	for _, node in images() do
		for _, asset in RETIRED do
			assert(node.Image ~= asset, "No retired full-screen painting remains")
		end
		assert(node.Size.X.Scale == 0 or node.Parent ~= planesFolder, "Planes are pixel-sized sprites")
		assert(node.ResampleMode == roblox.Enum.ResamplerMode.Pixelated, "Pixel art stays crisp")
		assert(node.ImageRectSize.X > 0 and node.ImageRectSize.Y > 0, "Every plane is an atlas sprite")
	end
	assert(visibleImages() <= 40, "Only nearby planes draw")
end
sceneryBudget()

local function opening()
	assert(shown("pond") and shown("rootL") and shown("rootR"), "0 m opens on the forest pond")
	assert(not shown("canopy") and not shown("mountains") and not shown("earth"), "Higher zones wait above")
	assert(effectsShown("Leaf") == 0 and effectsShown("Twinkle") == 0, "No stray particles at the pond")
	assert(effectsShown("Firefly") > 0, "Fireflies drift over the pond")
end
step(0.05)
opening()

-- Every zone has its planes, and the camera passes through them in order.
local trackPerArt = SceneArt.TRACK_PER_ART
-- Leafcrown -> Quilted Vale: the climber gains real metres through the tall treetops; the pill flips at
-- 450 m (ruler landmark too), and the lobby below 60 m and every zone from 1,000 m keep their track.
local Bands = modules.Bands
assert(Bands.list[Bands.index(400)].name == "Leafcrown", "Still in the treetops at 400 m")
assert(Bands.list[Bands.index(450)].name == "Quilted Vale", "The village pill starts at 450 m")
assert(math.abs(World.altitudeToPixels(60) - 1192.5) < 0.01, "Lobby track unchanged at 60 m")
assert(math.abs(World.altitudeToPixels(1000) - 3422.1509) < 0.01, "Mountains keep their track at 1,000 m")
for a = 0, 1100, 5 do
	assert(World.altitudeToPixels(a + 5) > World.altitudeToPixels(a), "The track climbs monotonically")
end
local village = nil
for _, landmark in require("../src/shared/Landmarks") :: any do
	if landmark.name == "Village Rooftops" then
		village = landmark.height
	end
end
assert(village == Bands.list[Bands.index(450)].first, "Ruler's Village landmark matches the pill")
local zones = {
	{ altitude = 0, planes = { "pond", "deepWoods", "farTrunks", "midTrunks", "rootL", "boughL", "boughR", "mist", "sunbeamA", "sunbeamB" } },
	{ altitude = 20, planes = { "deepWoods", "farTrunks", "midTrunks", "sideBoughL", "sideBoughR", "climbBeams" } },
	{ altitude = 100, planes = { "canopy", "canopyHemBottom", "deepWoods", "midTrunks" } },
	{ altitude = 220, planes = { "canopy", "vale", "valeFringe", "ledges" } },
	{ altitude = 250, planes = { "canopy", "canopyCore", "vale", "ledges" } },
	{ altitude = 450, planes = { "vale", "sideRidges", "ledges", "valeBeams", "cumulusBand", "valeHills" } },
	{ altitude = 600, planes = { "vale", "sideRidges", "cumulusBand", "valeHills", "skyGlow" } },
	{ altitude = 850, planes = { "vale", "sideRidges", "cumulusBand", "valeHills", "cloudDeck" } },
	{ altitude = 1100, planes = { "summits", "horizonPeaks", "seaGlow", "seaPath", "seaFront", "mtBeams", "cloudDeck" } },
	{ altitude = 2500, planes = { "summits", "horizonPeaks", "seaGlow", "seaPath", "seaFront", "mtBeams" } },
	{ altitude = 5000, planes = { "summits", "horizonPeaks", "seaGlow", "seaPath" } },
	{ altitude = 13000, planes = { "earth", "stars", "auroraA", "auroraB" } },
	{ altitude = 25000, planes = { "earth", "stars" } },
}
local sceneryTest = modules.Scenery.create(parent)
local testRoot = assert(parent:FindFirstChild("Scenery")) :: Frame
(testRoot :: any).AbsoluteSize = roblox.Vector2.new(WIDTH, HEIGHT)
local testPlanes = assert(testRoot:FindFirstChild("Planes")) :: Frame
local function testShown(name: string): ImageLabel?
	for _, node in testPlanes:GetChildren() do
		if node.Name == name and (node :: ImageLabel).Visible and (node :: ImageLabel).ImageTransparency < 1 then
			return node :: ImageLabel
		end
	end
	return nil
end
for _, zone in zones do
	sceneryTest.update(World.altitudeToPixels(zone.altitude), HEIGHT, 3, false, 300)
	for _, name in zone.planes do
		assert(testShown(name), `{name} is visible at {zone.altitude} m`)
	end
	if zone.altitude >= 100 then
		for _, name in { "mist", "sunbeamA", "sunbeamB", "pond" } do
			assert(not testShown(name), `Fernhollow's {name} has lifted by {zone.altitude} m`)
		end
	end
	if zone.altitude >= 1000 then
		-- No muddy hill strips, old banks or valley cumulus under the mountain zone's cloud sea.
		for _, name in { "vale", "sideRidges", "ledges", "valeFringe", "valeHills", "cumulusBand", "skyGlow", "puffA", "puffB", "puffC", "balloonA", "balloonB" } do
			assert(not testShown(name), `The village's {name} has handed over by {zone.altitude} m`)
		end
		-- atlas5's older spiky peaks and puffball sea stay packed but are never drawn.
		for _, name in { "peaks", "farPeaks", "seaFar", "seaMid", "seaNear" } do
			assert(not testShown(name), `The retired {name} is not drawn at {zone.altitude} m`)
		end
	end
	if zone.altitude < 11300 or zone.altitude > 15300 then
		assert(not testShown("auroraA") and not testShown("auroraB"), `Aurora stays in the 11.5 - 15 km window ({zone.altitude} m)`)
	end
	if zone.altitude >= 2500 then
		assert(not testShown("cloudDeck"), `The cloud deck has sunk away by {zone.altitude} m`)
	end
	local sunsetFrame = assert(testRoot:FindFirstChild("Sunset")) :: Frame
	local glowing = sunsetFrame.Visible and sunsetFrame.BackgroundTransparency < 0.5
	local inZone = zone.altitude >= 1000 and zone.altitude <= 5000
	assert(glowing == inZone, `Sunset sky glows only through the mountain zone (at {zone.altitude} m)`)
end
-- The big peaks sit on the left, the small horizon range on the right.
sceneryTest.update(World.altitudeToPixels(2500), HEIGHT, 3, false, 300)
local bigPeaks = assert(testShown("summits"))
local horizon = assert(testShown("horizonPeaks"))
assert(bigPeaks.Position.X.Offset <= 0 and bigPeaks.AnchorPoint.X == 0, "Frostspire peaks anchor on the left")
assert(horizon.Position.X.Offset + horizon.Size.X.Offset >= WIDTH - 1, "Horizon peaks sit on the far right")
-- Depth: each mountain-zone plane rises a distinct amount between 2,000 m and 4,000 m, far to near.
local function lift(name: string): number
	sceneryTest.update(World.altitudeToPixels(2000), HEIGHT, 3, false, 300)
	local a = (assert(testShown(name)) :: ImageLabel).Position.Y.Offset
	sceneryTest.update(World.altitudeToPixels(4000), HEIGHT, 3, false, 300)
	return (assert(testShown(name)) :: ImageLabel).Position.Y.Offset - a
end
local depthOrder = { "horizonPeaks", "seaGlow", "summits", "seaPath", "seaFront" }
for i = 2, #depthOrder do
	assert(lift(depthOrder[i]) > lift(depthOrder[i - 1]), `{depthOrder[i]} parallaxes faster than {depthOrder[i - 1]}`)
end
-- Lobby art lives in its own atlas so the uploaded higher-zone atlases never change.
for _, name in { "pond", "rootL", "rootR", "shaftL", "boughL", "mist", "sunbeamA" } do
	assert(SceneArt.sprites[name].atlas == 3, `{name} is Fernhollow lobby art (atlas3)`)
end
-- The towering climb forest has its own atlas too (with the vale's horizon, treetop hem and sky life), and
-- the forest backdrop is gone before the vale's skyline and the sky above it come into view (~c 548).
local FOREST = { "deepWoods", "farTrunks", "midTrunks", "sideBoughL", "sideBoughR", "canopyHemTop", "canopyHemBottom", "climbBeams" }
local VALE_SKY = { "valeFringe", "valeHills", "cumulusBand", "skyGlow", "puffA", "puffB", "puffC", "balloonA", "balloonB" }
for _, name in table.move(VALE_SKY, 1, #VALE_SKY, #FOREST + 1, table.clone(FOREST)) do
	assert(SceneArt.sprites[name].atlas == 6, `{name} is Timber Hall / Leafcrown / Quilted Vale sky art (atlas6)`)
end
for _, entry in SceneArt.layout do
	if table.find({ "deepWoods", "farTrunks", "midTrunks", "sideBoughL", "sideBoughR", "climbBeams" }, entry.sprite) then
		assert(entry.show and entry.show[4] <= 540, `{entry.sprite} has faded out before the vale's skyline opens`)
	end
	-- The spiky haze ridge, dithered cloud banks, teal range and old cumulus no longer sit over the village.
	assert(not table.find({ "hillsFar", "mountains", "bankBack", "bankFront", "cloudA", "cloudB", "cloudC" }, entry.sprite), `{entry.sprite} is retired from the village sky`)
	-- The vale and its ridges never ghost over the trunks: opaque from the moment they slide in.
	if entry.sprite == "vale" or entry.sprite == "sideRidges" then
		assert(entry.show and entry.show[2] < 0, `{entry.sprite} is drawn opaque while the climber rises into it`)
	end
end
-- The treetop hem rides on the vale (same parallax), covering its bottom edge and the ridges' bottom edge.
local function layoutOf(name: string): any
	for _, entry in SceneArt.layout do
		if entry.sprite == name then
			return entry
		end
	end
	error(name)
end
local valeEntry, fringeEntry = layoutOf("vale"), layoutOf("valeFringe")
assert(fringeEntry.f == valeEntry.f and fringeEntry.z > layoutOf("sideRidges").z, "The treetop hem moves with the vale, over its ridges")
assert(fringeEntry.o < valeEntry.o and fringeEntry.o + SceneArt.sprites.valeFringe.h > valeEntry.o + 16, "The hem straddles the vale's bottom edge")
-- The lobby boughs part at the centre (no leaf bar across the screen when the climb begins).
assert(SceneArt.sprites.boughL.w <= 150 and SceneArt.sprites.crownTop == nil, "Side boughs stop well short of the centre")
-- An atlas without an uploaded ID still renders: AtlasPixels embeds its pixels and SceneArt names
-- the Studio-local copy; once an ID exists, neither fallback is shipped for it.
local atlasPixels = luau.load(fs.readFile("src/client/World/AtlasPixels.luau"))()
for index, id in SceneArt.atlases do
	local embeddedPixels = atlasPixels[index]
	if id == "" then
		assert(embeddedPixels and embeddedPixels.bytes == embeddedPixels.w * embeddedPixels.h * 4, `atlas{index} pixels are embedded`)
		assert(string.find(SceneArt.localAtlases[index], `^rbxasset://textures/noillirk/atlas{index}%-`), `atlas{index} has a Studio-local copy`)
	else
		assert(embeddedPixels == nil and SceneArt.localAtlases[index] == "", `atlas{index} uses only its uploaded ID`)
	end
end
-- The lobby's pond ripples stay inside the redrawn pond.
local ripple = SceneArt.meta.pondRipple
assert(ripple.x - ripple.rx > 130 and ripple.x + ripple.rx < 300 and ripple.y + ripple.ry < SceneArt.sprites.pond.h, "Pond ripples sit on the water")
for _, name in { "vale", "sideRidges", "ledges", "valeBeams", "blades", "train" } do
	assert(SceneArt.sprites[name].atlas == 4, `{name} is Quilted Vale village art (atlas4)`)
end
local village = SceneArt.meta
assert(#village.hubs.sideRidges == 4 and #village.smoke.ledges == 4, "Four ridge windmills and four smoking cottages")
for _, hub in village.hubs.sideRidges do
	assert(hub.x < 160 or hub.x > 320, "Windmills stand only on the far left and right ridges")
end
for _, name in { "peaks", "farPeaks", "seaFar", "seaMid", "seaNear", "mtBeams" } do
	assert(SceneArt.sprites[name].atlas == 5, `{name} is Frostspire mountain art (atlas5)`)
end
-- The cloud deck, sunset summits and three-tone cloud sea live in their own atlas (atlas5 never changes).
local SUNSET_ART = { "cloudDeck", "summits", "horizonPeaks", "seaGlow", "seaPath", "seaFront" }
for _, name in SUNSET_ART do
	assert(SceneArt.sprites[name].atlas == 7, `{name} is sunset mountain art (atlas7)`)
end
for _, entry in SceneArt.layout do
	assert(not table.find({ "peaks", "farPeaks", "seaFar", "seaMid", "seaNear" }, entry.sprite), `{entry.sprite} is retired from the mountain zone`)
end
-- Village -> mountains never cross-fades: the village switches off and the sunset world on while the
-- opaque cloud deck covers the whole screen (checked on wide, 16:9, 4:3 and tall phone viewports).
local VILLAGE_OUT = { "vale", "sideRidges", "valeBeams", "valeHills", "cumulusBand", "skyGlow", "puffA", "puffB", "puffC", "balloonA", "balloonB" }
local switchC: number? = nil
for _, entry in SceneArt.layout do
	if table.find(VILLAGE_OUT, entry.sprite) then
		switchC = switchC or entry.show[3]
		assert(entry.show[3] == switchC and entry.show[4] - entry.show[3] <= 1, `{entry.sprite} switches off at the deck's cover`)
	elseif table.find(SUNSET_ART, entry.sprite) and entry.sprite ~= "cloudDeck" or entry.sprite == "mtBeams" then
		assert(entry.show[2] == switchC and entry.show[2] - entry.show[1] <= 1, `{entry.sprite} switches on at the deck's cover`)
	end
end
assert(switchC and SceneArt.sunset.show[2] == switchC, "The sunset sky switches on under the deck too")
local deckSprite = SceneArt.sprites.cloudDeck
for _, size in { { 1920, 1080 }, { 2560, 1080 }, { 1024, 768 }, { 1080, 720 }, { 390, 844 } } do
	local w, h = size[1], size[2]
	;(testRoot :: any).AbsoluteSize = roblox.Vector2.new(w, h)
	for _, c in { (switchC :: number) - 1, (switchC :: number) + 1 } do
		sceneryTest.update(c * trackPerArt, h, 3, false, h * 0.45)
		local deck = assert(testShown("cloudDeck"), "The deck is on screen at the switch")
		local k = deck.Size.Y.Offset / deckSprite.h
		local bottom = deck.Position.Y.Offset
		-- Opaque between its domes (top 62 rows) and its hanging underside (bottom 30 rows).
		assert(bottom - 30 * k >= h and bottom - (deckSprite.h - 62) * k <= 0, `The deck covers a {w}x{h} screen at c {c}`)
	end
end
;(testRoot :: any).AbsoluteSize = roblox.Vector2.new(WIDTH, HEIGHT)
for _, name in { "canopy", "mountains", "earth", "stars" } do
	assert(SceneArt.sprites[name].atlas <= 2, `{name} stays in the uploaded atlases`)
end

-- Parallax: far trunks scroll slower than the pond, foreground redwoods faster.
local function bottomAt(name: string, pixels: number): number
	sceneryTest.update(pixels, HEIGHT, 0, true, 300)
	return assert(testShown(name), name).Position.Y.Offset
end
local pondMove = bottomAt("pond", 120) - bottomAt("pond", 0)
local farMove = bottomAt("farTrunks", 120) - bottomAt("farTrunks", 0)
local rootMove = bottomAt("rootL", 120) - bottomAt("rootL", 0)
assert(farMove > 0 and farMove < pondMove and pondMove < rootMove, "Planes move at distinct parallax speeds")
local k = math.max(2, math.floor(HEIGHT / 190 + 0.5), math.ceil(WIDTH / SceneArt.sprites.pond.w))
assert(math.abs(pondMove - 120 / trackPerArt * k) <= 1, "The ground plane tracks the climb exactly")

-- Continuous coverage: some plane is always on screen and the sky gradient changes with height.
local skyGradient = assert(testRoot:FindFirstChild("Sky"):FindFirstChildOfClass("UIGradient"))
local lastColor = nil
local changes = 0
for altitude = 0, 30000, 250 do
	sceneryTest.update(World.altitudeToPixels(altitude), HEIGHT, 0, true, 300)
	local any = false
	for _, node in testPlanes:GetChildren() do
		if (node :: ImageLabel).Visible and (node :: ImageLabel).ImageTransparency < 1 then
			any = true
		end
	end
	assert(any, `Scenery draws something at {altitude} m`)
	local color = skyGradient.Color.Keypoints[1].Value
	if lastColor and color ~= lastColor then
		changes += 1
	end
	lastColor = color
end
assert(changes > 20, "The sky shifts smoothly with altitude")

-- Reduce Motion holds a static pose; normal motion animates the fireflies.
sceneryTest.update(0, HEIGHT, 10, true, 300)
local fly = assert(testRoot:FindFirstChild("Effects"):FindFirstChild("Firefly")) :: Frame
local flyPosition = fly.Position
sceneryTest.update(0, HEIGHT, 13, true, 300)
assert(fly.Position == flyPosition, "Reduce Motion holds a static atmosphere pose")
sceneryTest.update(0, HEIGHT, 13, false, 300)
assert(fly.Position ~= flyPosition, "Atmosphere animates normally")
testRoot:Destroy()

local track = assert(world.layer:FindFirstChild("WorldTrack", true), "The World has a track")
local dim = assert(world.layer:FindFirstChild("QuestionDim"), "The World has a dim layer") :: Frame
local band = assert(world.layer:FindFirstChild("Band"), "The World has a band banner") :: Frame
local weather = assert(world.layer:FindFirstChild("Weather"), "The World has a weather layer") :: Frame
assert(
	band.ZIndex > dim.ZIndex and dim.ZIndex > weather.ZIndex and dim.Parent == band.Parent,
	"The dim layers between the weather and banner"
)
local cloudStream, airRush = world.layer.CloudStream :: CanvasGroup, world.layer.AirRush :: Frame
assert(
	scenery.ZIndex == 1
		and weather.ZIndex == 2
		and cloudStream.ZIndex == 3
		and airRush.ZIndex == 4
		and dim.ZIndex == 5
		and band.ZIndex == 6,
	"The world layers keep their render order"
)
assert(not dim.Visible and dim.BackgroundTransparency == 1, "The World starts clear")
world.dim(true)
step(0.08)
assert(
	dim.Visible and dim.BackgroundTransparency < 1 and dim.BackgroundTransparency > 0.65,
	"The dim eases in"
)
for _ = 1, 3 do
	step(0.08)
end
assert(math.abs(dim.BackgroundTransparency - 0.65) < 1e-6, "The dim reaches 35% opacity")
world.dim(false)
step(0.06)
assert(
	dim.Visible and dim.BackgroundTransparency < 1 and dim.BackgroundTransparency > 0.65,
	"The dim eases out"
)
for _ = 1, 2 do
	step(0.08)
end
assert(not dim.Visible and dim.BackgroundTransparency == 1, "Closing the card clears the backdrop")

local function pool()
	local result = {}
	for _, child in track:GetChildren() do
		if child.Name == "MilestoneGate" then
			local root = child :: Frame
			table.insert(result, {
				root = root,
				label = assert(root:FindFirstChild("Altitude"), "Each ring has an altitude label") :: TextLabel,
				spark = assert(root:FindFirstChild("GateSpark"), "Each ring has a pooled spark") :: Frame,
			})
		end
	end
	return result
end
local gates = pool()
assert(#gates > 0 and #gates <= 3, "At most three milestone gates")
local function quiet()
	for _, gate in gates do
		assert(not gate.root.Visible or not gate.spark.Visible, "Unexpected milestone pulse")
	end
end

world.dim(true)
step(0.1)
world.reset()
assert(world.currentAltitude.Value == 0 and track.Position.Y.Offset == 920, "Reset lands immediately")
assert(not dim.Visible and dim.BackgroundTransparency == 1, "Reset clears the backdrop immediately")
step(0.05)
quiet()
opening()

world.setAltitude(3000, 1, nil, now - 2)
step(0.05)
world.setAltitude(0, 0, nil, nil, nil, nil)
local descendingFrom = world.currentAltitude.Value
assert(descendingFrom == 3000, "An untimed drop starts from the current altitude")
for frame = 1, 22 do
	step(0.1)
	local altitude = world.currentAltitude.Value
	assert(altitude < descendingFrom and (frame == 22 or altitude > 0), "The drop glides toward zero")
	descendingFrom = altitude
	quiet()
end
assert(world.currentAltitude.Value == 0, "The descent lands in Fernhollow")

world.setAltitude(100, 0.5)
for _ = 1, 10 do
	step(0.05)
end
local first = nil
for _, gate in gates do
	if gate.root.Visible and gate.label.Text == "100 m" and gate.spark.Visible then
		first = gate
	end
end
local pulsingGate = assert(first, "The pulse survives arrival at the gate height")
world.gateLabels(false)
step(0.075)
assert(
	pulsingGate.label.Visible
		and pulsingGate.label.TextTransparency > 0
		and pulsingGate.label.TextTransparency < 1,
	"The gate label fades out gradually"
)
step(0.1)
assert(
	not pulsingGate.label.Visible and pulsingGate.label.BackgroundTransparency == 1,
	"The fade hides the label"
)
assert(
	pulsingGate.root.Visible and pulsingGate.spark.Visible,
	"Hiding labels leaves the rim and pulse active"
)
world.gateLabels(true)
step(0.075)
assert(
	pulsingGate.label.Visible
		and pulsingGate.label.TextTransparency > 0
		and pulsingGate.label.TextTransparency < 1,
	"The gate label fades in gradually"
)
step(0.1)
assert(pulsingGate.label.TextTransparency == 0, "The label fades back in")
step(0.1)
step(0.1)
assert(pulsingGate.spark.Visible, "The pulse lasts for 0.6 seconds after crossing")
step(0.1)
quiet()

world.reset()
step(0.05)
quiet()
local marks = {
	100,
	250,
	500,
	750,
	1000,
	2000,
	4000,
	6000,
	8000,
	10000,
	12500,
	15000,
	20000,
	25000,
	30000,
	40000,
	50000,
	60000,
	75000,
	100000,
}
local required: { [string]: number } = {}
for i, altitude in marks do
	required[Screen.format(altitude) .. " m"] = altitude
	if altitude > 1000 then
		assert(
			World.altitudeToPixels(altitude) - World.altitudeToPixels(marks[i - 1]) >= 560,
			`Gate at {altitude} m is at least 560 track pixels from the previous gate`
		)
	end
end
local seen: { [number]: number } = {}
local lastPulsing: { [number]: boolean } = {}
local duration = 44
world.setAltitude(Config.MaxAltitude, duration)
for _ = 1, duration * 20 + 1 do
	step(0.05)
	sceneryBudget()
	local pulsing: { [number]: boolean } = {}
	for _, gate in gates do
		if gate.root.Visible then
			local altitude = assert(required[gate.label.Text], `Unexpected milestone label {gate.label.Text}`)
			assert(
				math.abs(gate.root.Position.Y.Offset + 920 + World.altitudeToPixels(altitude)) <= 1,
				"Rings use track pixels"
			)
			if gate.spark.Visible then
				assert(
					world.currentAltitude.Value + 1e-6 >= altitude,
					"A pulse starts after the center crosses the ring"
				)
				assert(not pulsing[altitude], "One pooled ring per milestone")
				pulsing[altitude] = true
				if not lastPulsing[altitude] then
					seen[altitude] = (seen[altitude] or 0) + 1
				end
			end
		end
	end
	lastPulsing = pulsing
end
assert(world.currentAltitude.Value == Config.MaxAltitude, "The World reaches the Moon Gate")
for _, altitude in marks do
	assert(seen[altitude] == 1, `Expected exactly one pulse at {altitude} m, saw {seen[altitude]}`)
end
for index, gate in pool() do
	assert(gate.root == gates[index].root, "The full climb reuses the initial gate pool")
end
assert(Kit.guiCount(world.layer) == total, "Stepping the World creates no GUI objects")

world.gateLabels(false)
step(0.1)
step(0.1)
for _, gate in gates do
	assert(not gate.label.Visible, "Reveal hides every pooled label")
end
world.reset()
for _, gate in gates do
	assert(
		gate.label.Visible and gate.label.TextTransparency == 0,
		"Reset restores the pooled labels immediately"
	)
end
step(0.05)
opening()
quiet()
for _, child in band:GetChildren() do
	if child:IsA("Frame") then
		assert(not child.Visible, "Reset clears every summit spark")
	elseif child:IsA("TextLabel") then
		assert(child.Text == "Fernhollow", "Reset restores the original band name")
	end
end
world.setAltitude(500, 1, nil, now - 2)
step(0.05)
quiet()
world.setAltitude(550, 0.3, nil, now, 500)
for _ = 1, 4 do
	step(0.1)
	quiet()
end

-- Village answers (settled below 750 m) keep the scenery crisp: zero cloud puffs, a small strike burst.
local function visibleIn(folder: Instance, name: string?): number
	local count = 0
	for _, child in folder:GetChildren() do
		if child:IsA("GuiObject") and child.Visible and (name == nil or child.Name == name) then
			count += 1
		end
	end
	return count
end
world.setAltitude(300, 1, nil, now - 2)
step(0.05)
world.setAltitude(700, 2, 3, now, 300, 6)
step(0.1)
step(0.3)
assert(not cloudStream.Visible, "No cloud stream after an answer below 750 m")
local villageStrikes = visibleIn(airRush, "SpeedStrike")
assert(villageStrikes > 0 and villageStrikes <= 5, "A small strike burst below 750 m")
assert(visibleIn(airRush) <= 15, "Only sparse streaks and strikes below 750 m (no puffs, ribbons or arcs)")
world.setAltitude(1000, 1, nil, now - 2)
step(0.05)
world.setAltitude(3000, 2, 3, now, 1000, 6)
step(0.1)
step(0.3)
assert(cloudStream.Visible, "The Jet Stream cloud stream still plays above 750 m")
assert(visibleIn(airRush, "SpeedStrike") >= 20, "Full strike bursts above 750 m")
world.setAltitude(3000, 2, nil, now - 5)
step(0.05)
world.reset()
step(0.05)

Screen.reduceMotion = true
world.gateLabels(false)
for _, gate in gates do
	assert(not gate.label.Visible, "Reduced motion hides labels immediately")
end
world.gateLabels(true)
for _, gate in gates do
	assert(gate.label.Visible, "Reduced motion restores labels immediately")
end
world.dim(true)
assert(dim.Visible and math.abs(dim.BackgroundTransparency - 0.65) < 1e-6, "Reduced motion dims instantly")
world.dim(false)
assert(not dim.Visible and dim.BackgroundTransparency == 1, "Reduced motion clears instantly")
world.setAltitude(750, 0.3)
step(0.05)
assert(world.currentAltitude.Value == 750, "Reduced motion settles at the requested altitude")
quiet()
local staticGate = false
for _, gate in gates do
	staticGate = staticGate or (gate.root.Visible and gate.label.Text == "750 m")
end
assert(staticGate, "Reduced motion keeps the static ring")
world.reset()
step(0.05)
assert(world.currentAltitude.Value == 0 and not dim.Visible, "A new run starts in the undimmed clearing")
quiet()
world.destroy()
assert(render == nil, "Destroy disconnects the render loop")
print(
	`World passed the connected parallax climb, {#marks} milestone crossings, gate pooling and fades, reset and dim easing`
)

