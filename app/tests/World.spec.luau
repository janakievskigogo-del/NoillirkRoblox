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
	StarterGui = {},
	TextService = {},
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
local modules: { [string]: any } =
	{ Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any }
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
		(gui :: any).AbsoluteSize = absoluteSize(gui);
		(gui :: any).AbsolutePosition = roblox.Vector2.zero
	end
end
-- The first frame pools every scenery copy for this viewport; later frames must create nothing.
step(0)
local total = Kit.guiCount(world.layer)
local effectPools = 0
for _, name in { "Weather", "CloudStream", "AirRush" } do
	effectPools += 1 + Kit.guiCount(assert(world.layer:FindFirstChild(name)))
end
assert(effectPools == 424, "Weather (snow only), cloud and rush keep fixed pools (no ribbons or arcs)")
-- (The valley's living sky and water add ~120 pooled elements; the whole world stays under 950.)
-- (Four more since the framing trunks run on up into their leaves.)
assert(total - effectPools < 504, "World budget beyond the existing effect pools")
assert(total < 950, "Every pooled world element stays under 950")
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
-- Plane copies sit in Planes or in one of its worlds (MountainBack / ValleyWorld / MountainWorld); a copy
-- is drawn only while its world is visible.
local WORLDS = { "MountainBack", "ValleyWorld", "MountainWorld" }
local function planeCopies(): { ImageLabel }
	local list = {}
	local function take(container: Instance, open: boolean)
		for _, node in container:GetChildren() do
			if node:IsA("ImageLabel") then
				if open then
					table.insert(list, node)
				end
			elseif node:IsA("Frame") and table.find(WORLDS, node.Name) then
				take(node, open and node.Visible)
			end
		end
	end
	take(planesFolder, true)
	return list
end
local function isPlaneCopy(node: Instance): boolean
	local parent = node.Parent
	return parent == planesFolder
		or (parent ~= nil and table.find(WORLDS, parent.Name) ~= nil and parent.Parent == planesFolder)
end
local function visibleImages(): number
	local count = 0
	for _, node in planeCopies() do
		if node.Visible and node.ImageTransparency < 1 then
			count += 1
		end
	end
	return count
end
local function shown(name: string): boolean
	for _, node in planeCopies() do
		if
			node.Name == name
			and (node :: ImageLabel).Visible
			and (node :: ImageLabel).ImageTransparency < 1
		then
			return true
		end
	end
	return false
end
local function firstShown(name: string): ImageLabel
	for _, node in planeCopies() do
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
		assert(node.Size.X.Scale == 0 or not isPlaneCopy(node), "Planes are pixel-sized sprites")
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
	if landmark.name == "Village" then
		village = landmark.height
	end
end
assert(
	village == 500 and Bands.list[Bands.index(village)].name == "Quilted Vale",
	"Ruler's 500 m Village is in the village"
)
local zones = {
	{
		altitude = 0,
		planes = {
			"pond",
			"deepWoods",
			"farTrunks",
			"midTrunks",
			"rootL",
			"boughL",
			"boughR",
			"mist",
			"sunbeamA",
			"sunbeamB",
		},
	},
	{
		altitude = 20,
		planes = { "deepWoods", "farTrunks", "midTrunks", "sideBoughL", "sideBoughR", "climbBeams" },
	},
	{ altitude = 100, planes = { "canopy", "canopyHemBottom", "deepWoods", "midTrunks" } },
	{ altitude = 220, planes = { "canopy", "valley", "valeFringe" } },
	{ altitude = 250, planes = { "canopy", "canopyCore", "valley" } },
	{ altitude = 450, planes = { "valley", "valleyBeams", "cumulusBand" } },
	{ altitude = 600, planes = { "valley", "cumulusBand", "skyGlow" } },
	{
		altitude = 850,
		planes = { "valley", "cumulusBand", "wispA", "cumulusC", "cloudSea", "massif", "farRange" },
	},
	{ altitude = 1000, planes = { "cloudSea", "cliffsFront", "massif", "farRange" } },
	{
		altitude = 1100,
		planes = { "farRange", "cloudFloor", "massif", "cloudSea", "cliffsBack", "cliffsFront" },
	},
	{ altitude = 2500, planes = { "farRange", "cloudFloor", "massif", "cloudSea" } },
	{ altitude = 5000, planes = { "farRange", "cloudFloor", "massif", "cloudSea" } },
	{ altitude = 7500, planes = { "farRange", "cloudFloor", "massif", "cloudSea" } },
	-- UpperSky keeps the aurora ribbons to the 11.5 - 15 km window.
	{ altitude = 13000, planes = { "auroraA", "auroraB", "stars" } },
	{ altitude = 25000, planes = { "earth", "stars" } },
}
local sceneryTest = modules.Scenery.create(parent)
local testRoot = assert(parent:FindFirstChild("Scenery")) :: Frame
(testRoot :: any).AbsoluteSize = roblox.Vector2.new(WIDTH, HEIGHT)
local testPlanes = assert(testRoot:FindFirstChild("Planes")) :: Frame
-- The front sky layer reads its on-screen top (the biplane stays below the screen's top edge).
for _, gui in { world.layer:FindFirstChild("SkyFront", true), testPlanes:FindFirstChild("SkyFront") } do
	(gui :: any).AbsolutePosition = roblox.Vector2.new(0, -58)
end
-- A plane copy counts as shown when it and every frame between it and Planes (its world) are visible.
local function testShown(name: string): ImageLabel?
	for _, node in testPlanes:GetDescendants() do
		if node.Name == name and node:IsA("ImageLabel") and node.Visible and node.ImageTransparency < 1 then
			local ancestor = node.Parent
			while ancestor and ancestor ~= testPlanes and (ancestor :: GuiObject).Visible do
				ancestor = ancestor.Parent
			end
			if ancestor == testPlanes then
				return node :: ImageLabel
			end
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
	if zone.altitude >= 1100 then
		-- No muddy hill strips, old banks or valley cumulus under the mountain zone's cloud sea.
		for _, name in
			{
				"valley",
				"valleyBeams",
				"valeFringe",
				"cumulusBand",
				"skyGlow",
				"puffA",
				"puffB",
				"puffC",
				"balloonA",
				"balloonB",
			}
		do
			assert(not testShown(name), `The village's {name} has handed over by {zone.altitude} m`)
		end
		-- atlas5's older spiky peaks, puffball sea and beams stay packed but are never drawn.
		for _, name in { "peaks", "farPeaks", "seaFar", "seaMid", "seaNear", "mtBeams" } do
			assert(not testShown(name), `The retired {name} is not drawn at {zone.altitude} m`)
		end
	end
	if zone.altitude < 11300 or zone.altitude > 15300 then
		assert(
			not testShown("auroraA") and not testShown("auroraB"),
			`Aurora stays in the 11.5 - 15 km window ({zone.altitude} m)`
		)
	end
	if zone.altitude >= 2500 then
		assert(not testShown("cloudDeck"), `The cloud deck has sunk away by {zone.altitude} m`)
	end
	assert(
		not testShown("cloudDeck"),
		`The retired full-screen cloud deck is never drawn ({zone.altitude} m)`
	)
	local sunsetFrame = assert(testRoot:FindFirstChild("Sunset")) :: Frame
	local glowing = sunsetFrame.Visible and sunsetFrame.BackgroundTransparency < 0.5
	local inZone = zone.altitude >= 1000 and zone.altitude <= 7500
	assert(glowing == inZone, `Sunset sky glows only through the mountain zone (at {zone.altitude} m)`)
end
-- The massif sits on the left; the distant range opens up on the right.
sceneryTest.update(World.altitudeToPixels(2500), HEIGHT, 3, false, 300)
local bigPeaks = assert(testShown("massif"))
local horizon = assert(testShown("farRange"))
assert(
	bigPeaks.Position.X.Offset <= 0 and bigPeaks.AnchorPoint.X == 0,
	"The Frostspire massif anchors on the left"
)
assert(
	horizon.Position.X.Offset + horizon.Size.X.Offset >= WIDTH - 1,
	"The distant range sits on the far right"
)
-- Depth: each mountain-zone plane rises a distinct amount over a climb, far to near.
local function lift(name: string, from: number, to: number): number
	sceneryTest.update(World.altitudeToPixels(from), HEIGHT, 3, false, 300)
	local a = (assert(testShown(name), `{name} shows at {from} m`) :: ImageLabel).Position.Y.Offset
	sceneryTest.update(World.altitudeToPixels(to), HEIGHT, 3, false, 300)
	return (assert(testShown(name), `{name} shows at {to} m`) :: ImageLabel).Position.Y.Offset - a
end
local depthOrder = { "farRange", "cloudFloor", "massif", "cloudSea" }
for i = 2, #depthOrder do
	assert(
		lift(depthOrder[i], 2000, 4000) > lift(depthOrder[i - 1], 2000, 4000),
		`{depthOrder[i]} parallaxes faster than {depthOrder[i - 1]}`
	)
end
-- The stepped cliffs rise out of the lower cloud sea, nearer than all of it, and are climbed past early.
for _, pair in { { "cloudSea", "cliffsBack" }, { "cliffsBack", "cliffsFront" } } do
	assert(
		lift(pair[2], 1120, 1500) > lift(pair[1], 1120, 1500),
		`{pair[2]} parallaxes faster than {pair[1]}`
	)
end
for _, metres in { 3000, 5000 } do
	sceneryTest.update(World.altitudeToPixels(metres), HEIGHT, 3, false, 300)
	assert(
		not testShown("cliffsBack") and not testShown("cliffsFront"),
		`The cliffs are below the screen by {metres} m`
	)
end
-- The sunset cools from a peach-gold horizon toward twilight indigo higher up.
local function horizonColor(metres: number): Color3
	sceneryTest.update(World.altitudeToPixels(metres), HEIGHT, 3, false, 300)
	local gradient = assert((testRoot:FindFirstChild("Sunset") :: Frame):FindFirstChildOfClass("UIGradient"))
	local points = gradient.Color.Keypoints
	assert(#points <= 20, "The sunset gradient stays within Roblox's keypoint limit")
	return points[5].Value
end
local warm, cool = horizonColor(1500), horizonColor(7500)
assert(warm.R > 0.85 and warm.R > warm.B, "A warm peach-gold horizon low in the mountain zone")
assert(cool.B > cool.R and cool.R < warm.R - 0.3, "The horizon has cooled to twilight by 7,500 m")
-- Lobby art lives in its own atlas so the uploaded higher-zone atlases never change.
for _, name in { "pond", "rootL", "rootR", "shaftL", "boughL", "mist", "sunbeamA" } do
	assert(SceneArt.sprites[name].atlas == 3, `{name} is Fernhollow lobby art (atlas3)`)
end
-- The towering climb forest has its own atlas too (with the vale's horizon, treetop hem and sky life), and
-- the forest backdrop is gone before the vale's skyline and the sky above it come into view (~c 548).
local FOREST = {
	"deepWoods",
	"farTrunks",
	"midTrunks",
	"sideBoughL",
	"sideBoughR",
	"canopyHemTop",
	"canopyHemBottom",
	"climbBeams",
}
local VALE_SKY =
	{ "valeFringe", "valeHills", "cumulusBand", "skyGlow", "puffA", "puffB", "puffC", "balloonA", "balloonB" }
for _, name in table.move(VALE_SKY, 1, #VALE_SKY, #FOREST + 1, table.clone(FOREST)) do
	assert(
		SceneArt.sprites[name].atlas == 6,
		`{name} is Timber Hall / Leafcrown / Quilted Vale sky art (atlas6)`
	)
end
for _, entry in SceneArt.layout do
	if
		table.find(
			{ "deepWoods", "farTrunks", "midTrunks", "sideBoughL", "sideBoughR", "climbBeams" },
			entry.sprite
		)
	then
		assert(
			entry.show and entry.show[4] <= 540,
			`{entry.sprite} has faded out before the vale's skyline opens`
		)
	end
	-- The spiky haze ridge, dithered cloud banks, teal range and old cumulus no longer sit over the village.
	assert(
		not table.find(
			{ "hillsFar", "mountains", "bankBack", "bankFront", "cloudA", "cloudB", "cloudC" },
			entry.sprite
		),
		`{entry.sprite} is retired from the village sky`
	)
	-- The Quilted Vale village picture (cottages, bridges, side ridges, far hills) is retired: atlas4 stays
	-- packed and unchanged, but none of it is laid out any more.
	assert(
		not table.find(
			{ "vale", "sideRidges", "ledges", "valeBeams", "valeHills", "blades", "train" },
			entry.sprite
		),
		`{entry.sprite} is retired with the old village`
	)
	-- The valley never ghosts over the trunks: opaque from the moment it slides in.
	if entry.sprite == "valley" then
		assert(
			entry.show and entry.show[2] < 0,
			`{entry.sprite} is drawn opaque while the climber rises into it`
		)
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
local valeEntry, fringeEntry = layoutOf("valley"), layoutOf("valeFringe")
assert(
	fringeEntry.f == valeEntry.f and fringeEntry.z > valeEntry.z,
	"Leafcrown's treetop hem moves with the valley, in front of it"
)
assert(
	fringeEntry.o < valeEntry.o and fringeEntry.o + SceneArt.sprites.valeFringe.h > valeEntry.o + 16,
	"The hem straddles the valley's bottom edge"
)
-- The valley is ONE ground plane: nothing else in it has its own parallax, and its bottom edge sits exactly
-- where the old vale's did, so Leafcrown's canopy rows and hems stitch over it unchanged.
assert(
	valeEntry.f == 0.7 and valeEntry.o == 332 and valeEntry.tile == nil,
	"The valley plane keeps the vale's seam with Leafcrown"
)
for _, name in { "valley", "valleySails", "valleyFalls", "valleyBeams" } do
	assert(SceneArt.sprites[name].atlas == 8, `{name} is Windmill & Waterfall Valley art (atlas8)`)
end
do
	local loops = SceneArt.meta.loops.valley
	local sprite = SceneArt.sprites.valley
	local sails, falls = 0, 0
	for _, loop in loops do
		local strip = SceneArt.sprites[loop.sprite]
		assert(strip.w % loop.frames == 0, `{loop.name} frames tile its strip exactly`)
		assert(
			loop.x > 0 and loop.x < sprite.w and loop.y > 0 and loop.y < sprite.h,
			`{loop.name} is pinned inside the valley`
		)
		if loop.name == "WindmillSails" then
			sails += 1
		elseif loop.name == "Waterfall" then
			falls += 1
		end
	end
	assert(sails == 2 and falls == 1, "Two windmills (one sail loop each) and one waterfall")
	assert(loops[1].x < 160 and loops[2].x > 240, "One windmill on the left ridge, one on the right")
end
-- The lobby boughs part at the centre (no leaf bar across the screen when the climb begins).
assert(
	SceneArt.sprites.boughL.w <= 150 and SceneArt.sprites.crownTop == nil,
	"Side boughs stop well short of the centre"
)
-- An atlas without an uploaded ID still renders: AtlasPixels embeds its pixels and SceneArt names
-- the Studio-local copy; once an ID exists, neither fallback is shipped for it.
local atlasPixels = luau.load(fs.readFile("src/client/World/AtlasPixels.luau"))()
for index, id in SceneArt.atlases do
	local embeddedPixels = atlasPixels[index]
	if id == "" then
		assert(
			embeddedPixels and embeddedPixels.bytes == embeddedPixels.w * embeddedPixels.h * 4,
			`atlas{index} pixels are embedded`
		)
		assert(
			string.find(SceneArt.localAtlases[index], `^rbxasset://textures/noillirk/atlas{index}%-`),
			`atlas{index} has a Studio-local copy`
		)
	else
		assert(
			embeddedPixels == nil and SceneArt.localAtlases[index] == "",
			`atlas{index} uses only its uploaded ID`
		)
	end
end
-- The lobby's pond ripples stay inside the redrawn pond.
local ripple = SceneArt.meta.pondRipple
assert(
	ripple.x - ripple.rx > 130
		and ripple.x + ripple.rx < 300
		and ripple.y + ripple.ry < SceneArt.sprites.pond.h,
	"Pond ripples sit on the water"
)
-- The retired village art stays packed in atlas4 (uploaded, never changes).
for _, name in { "vale", "sideRidges", "ledges", "valeBeams", "blades", "train" } do
	assert(SceneArt.sprites[name].atlas == 4, `{name} is retired Quilted Vale village art (atlas4)`)
end
for _, name in { "peaks", "farPeaks", "seaFar", "seaMid", "seaNear", "mtBeams" } do
	assert(SceneArt.sprites[name].atlas == 5, `{name} is Frostspire mountain art (atlas5)`)
end
-- The massif, stepped cliffs, alpine pines and three-tone cloud sea live in their own atlas (atlas5 never changes).
local SUNSET_ART = { "farRange", "cloudFloor", "massif", "cloudSea", "cliffsBack", "cliffsFront" }
for _, name in SUNSET_ART do
	assert(SceneArt.sprites[name].atlas == 7, `{name} is sunset mountain art (atlas7)`)
end
for _, entry in SceneArt.layout do
	assert(
		not table.find({ "peaks", "farPeaks", "seaFar", "seaMid", "seaNear" }, entry.sprite),
		`{entry.sprite} is retired from the mountain zone`
	)
end
-- Valley -> mountains: past 750 m the sunset cloud deck (the three-tone cloud sea and its cliffs) rolls up
-- from the bottom of the screen and the valley sinks beneath it, while the far range, cloud floor and massif
-- come out behind the valley's skyline from under a veil painted like the sky. No ribbon, no seam, no clip.
local DECK = SceneArt.deck
local skyGradient = assert(testRoot:FindFirstChild("Sky"):FindFirstChildOfClass("UIGradient"))
assert(DECK and DECK.from == 743 and DECK.to == 886, "The deck rolls in over 750 - 1,150 m (c 743 - 886)")
local FAR_WORLD = { "farRange", "cloudFloor", "massif" }
local DECK_WORLD = { "cloudSea", "cliffsBack", "cliffsFront" }
local VALLEY_WORLD = {
	"valley",
	"valleyBeams",
	"valeFringe",
	"cumulusBand",
	"skyGlow",
	"balloonA",
	"balloonB",
	"wispA",
	"wispB",
	"wispC",
	"cumulusA",
	"cumulusB",
	"cumulusC",
}
local entries = {}
for _, entry in SceneArt.layout do
	assert(entry.sprite ~= "cloudDeck", "The old full-screen cloud deck is retired from the layout")
	assert(entry.sprite ~= "cloudRibbon", "The thin cloud ribbon (and its seam) is retired from the layout")
	if table.find(FAR_WORLD, entry.sprite) then
		assert(entry.world == "mb" and entry.deck == nil, `{entry.sprite} is a far plane, behind the valley`)
		assert(
			entry.show[2] == DECK.from,
			`{entry.sprite} comes out (under the veil) as the deck starts to rise`
		)
	elseif table.find(DECK_WORLD, entry.sprite) then
		assert(
			entry.world == "m" and type(entry.deck) == "number",
			`{entry.sprite} is a deck plane, in front of the valley`
		)
		assert(entry.show[2] == DECK.from, `{entry.sprite} starts rising at the deck's start`)
		entries[entry.sprite] = entry
	elseif table.find(VALLEY_WORLD, entry.sprite) then
		assert(entry.world == "v", `{entry.sprite} belongs to the valley world`)
		assert(
			not entry.show or entry.show[4] <= DECK.to,
			`{entry.sprite} has gone (under the deck) by the end of the roll-in`
		)
	end
end
assert(SceneArt.sunset.show[1] == DECK.from, "The sunset sky starts to glow as the deck starts to rise")
local worldFrames = {}
for _, name in WORLDS do
	local frame = assert(testPlanes:FindFirstChild(name), `The {name} world`) :: Frame
	assert(
		not frame.ClipsDescendants
			and frame.Size.X.Scale == 1
			and frame.Size.Y.Scale == 1
			and frame.Position.Y.Offset == 0,
		`{name} is screen-aligned and unclipped (no seam)`
	)
	table.insert(worldFrames, frame)
end
assert(
	worldFrames[1].ZIndex < worldFrames[2].ZIndex and worldFrames[2].ZIndex < worldFrames[3].ZIndex,
	"Far mountains < valley < cloud deck"
)
local veil = assert(worldFrames[1]:FindFirstChild("Veil"), "The far mountains have a veil") :: Frame
local veilGradient = assert(veil:FindFirstChildOfClass("UIGradient"))
local sunsetFrame = assert(testRoot:FindFirstChild("Sunset")) :: Frame
local sunsetGradient = assert(sunsetFrame:FindFirstChildOfClass("UIGradient"))
local function sequenceAt(points: { any }, u: number): number
	for i = 2, #points do
		if u <= points[i].Time then
			local a, b = points[i - 1], points[i]
			return a.Value + (b.Value - a.Value) * (u - a.Time) / (b.Time - a.Time)
		end
	end
	return points[#points].Value
end
-- cloudSea is solid (opaque across its whole width) from this art row down (tools/world_art/massif.js).
local SEA_SOLID = 53
for _, size in
	{
		{ 1920, 1080 },
		{ 2560, 1080 },
		{ 1024, 768 },
		{ 1080, 720 },
		{ 1466, 764 },
		{ 390, 844 },
		{ 844, 390 },
	}
do
	local w, h = size[1], size[2];
	(testRoot :: any).AbsoluteSize = roblox.Vector2.new(w, h)
	local k = math.max(2, math.floor(h / 190 + 0.5), math.ceil(w / SceneArt.sprites.pond.w))
	local lastTop: number? = nil
	local lastVeil, lastGlow = -1, -1
	for step = 0, 400 do
		local c = 700 + step * 0.5
		sceneryTest.update(c * trackPerArt, h, 3, false, h * 0.45)
		local where = `at c {c} ({w}x{h})`
		-- The deck's highest painted row (screen px), over its visible planes.
		local top = math.huge
		for name, entry in entries do
			local copy = testShown(name)
			if copy then
				local sprite = SceneArt.sprites[name]
				top = math.min(top, copy.Position.Y.Offset - (sprite.h - entry.deck) * k)
				if c >= DECK.to then
					local anchor = h * 0.45 + SceneArt.GROUND * k
					assert(
						copy.Position.Y.Offset == math.round(anchor + (c * entry.f - entry.o) * k),
						`{name} parallaxes plainly once the deck is in {where}`
					)
				end
			end
		end
		if c <= DECK.from - 1 then
			assert(top == math.huge, `No deck below 750 m {where}`)
			for _, name in FAR_WORLD do
				assert(not testShown(name), `No far mountain below 750 m {where}`)
			end
			assert(not sunsetFrame.Visible and not veil.Visible, `No sunset or veil below 750 m {where}`)
		else
			assert(top < math.huge, `The deck is on screen {where}`)
			if c <= DECK.from + 0.5 then
				assert(top >= h - 2 * k, `The deck enters from the screen's bottom edge, no pop-in {where}`)
			end
			if lastTop then
				assert(
					math.abs(top - lastTop) <= 2 * k,
					`The deck moves smoothly {where} ({lastTop} -> {top})`
				)
			end
			lastTop = top
			-- From 1,000 m the valley is wholly under the cloud sea's solid body (or gone).
			local valley = testShown("valley")
			local sea = testShown("cloudSea")
			if c >= World.altitudeToPixels(1000) / trackPerArt and valley and sea then
				local solid = sea.Position.Y.Offset - (SceneArt.sprites.cloudSea.h - SEA_SOLID) * k
				assert(
					valley.Position.Y.Offset - valley.Size.Y.Offset >= solid,
					`The valley is under the cloud deck {where}`
				)
			end
			-- The sunset glows up and the veil lifts, both monotonically.
			local glow = 1 - sunsetFrame.BackgroundTransparency
			assert(glow >= lastGlow, `The sunset never dims during the roll-in {where}`)
			lastGlow = glow
			local clear = if veil.Visible then sequenceAt(veilGradient.Transparency.Keypoints, 0.5) else 1
			assert(clear >= lastVeil - 1e-6, `The veil only ever lifts {where}`)
			lastVeil = clear
			assert(veil.Visible == (c < DECK.veil[2]), `The veil is gone once the deck is in {where}`)
			if veil.Visible then
				-- Painted exactly like the sky behind it: the base gradient under the sunset at its glow.
				local skyPoints = skyGradient.Color.Keypoints
				local sunsetPoints = sunsetGradient.Color.Keypoints
				for i, point in veilGradient.Color.Keypoints do
					local u = point.Time
					local base = skyPoints[1].Value:Lerp(skyPoints[#skyPoints].Value, u)
					local expected = base:Lerp(sunsetPoints[i].Value, glow)
					assert(math.abs(sunsetPoints[i].Time - u) < 1e-6, "The veil shares the sunset's stops")
					local miss = math.max(
						math.abs(point.Value.R - expected.R),
						math.abs(point.Value.G - expected.G),
						math.abs(point.Value.B - expected.B)
					)
					assert(miss < 1.5 / 255, `The veil matches the sky behind it {where} ({miss})`)
				end
			end
		end
	end
	assert(lastTop and lastTop < h * 0.8, `The deck has risen by 1,150 m on {w}x{h}`)
end
-- The far planes come out together: opaque under the veil (never one showing through another).
sceneryTest.update(World.altitudeToPixels(850), HEIGHT, 3, false, 300)
for _, name in FAR_WORLD do
	local copy = assert(testShown(name), `{name} is out at 850 m`)
	assert(copy.ImageTransparency == 0, `{name} is opaque under the veil`)
end
-- Resting views skip the 960 - 1,120 m band (the deck's last rise); the readout altitude is untouched outside it.
assert(
	World.restPixels(1020) >= World.altitudeToPixels(1110),
	"A climb ending at 1,020 m settles with the deck in"
)
assert(
	World.restPixels(950) == World.altitudeToPixels(950)
		and World.restPixels(1350) == World.altitudeToPixels(1350),
	"Rest views match the track outside the band"
);
(testRoot :: any).AbsoluteSize = roblox.Vector2.new(WIDTH, HEIGHT)
-- Gradual build-up: a couple of small wisps first, scattered cumulus later, open sky throughout.
local CLOUDS = { "wispA", "wispB", "wispC", "cumulusA", "cumulusB", "cumulusC" }
local function cloudsShown(metres: number): ({ string }, number)
	sceneryTest.update(World.altitudeToPixels(metres), HEIGHT, 3, false, 300)
	local names, area = {}, 0
	for _, node in testPlanes:GetDescendants() do
		if
			node:IsA("ImageLabel")
			and table.find(CLOUDS, node.Name)
			and testShown(node.Name)
			and node.Visible
		then
			local top = math.max(0, node.Position.Y.Offset - node.Size.Y.Offset)
			local bottom = math.min(HEIGHT, node.Position.Y.Offset)
			if bottom > top then
				table.insert(names, node.Name)
				area += (bottom - top) * node.Size.X.Offset
			end
		end
	end
	return names, area / (WIDTH * HEIGHT)
end
local early, earlyCover = cloudsShown(760)
assert(
	#early >= 1 and #early <= 3 and earlyCover <= 0.06,
	`Only a few small wisps near 760 m ({#early}, {earlyCover})`
)
for _, name in early do
	assert(string.sub(name, 1, 4) == "wisp", `Only wisps near 760 m (saw {name})`)
end
local mid, midCover = cloudsShown(900)
assert(
	#mid >= #early + 2 and midCover <= 0.3,
	`More scattered cumulus by 900 m with open sky between ({#mid}, {midCover})`
)

-- The valley's living sky (~280 m - 1,050 m): striped balloons, a red biplane with a dotted trail, free-flying
-- diamond kites with waving tails (no strings), bird flocks; and living water on the valley plane (river ripples,
-- sunlight sparkles, waterfall streaks and foam). Everything is pooled up front and Reduce Motion freezes it.
-- Ground pass: the right windmill stands on the right plateau's cliff edge (its hub 24 rows lower than
-- before, ~row 94 of the composed valley), and the sky-life clip follows the valley's painted tree line.
do
	local sails = {}
	for _, loop in (SceneArt.meta :: any).loops.valley do
		if loop.name == "WindmillSails" then
			table.insert(sails, loop)
		end
	end
	assert(
		#sails == 2 and sails[2].y >= 90 and sails[2].y > sails[1].y + 40,
		"The right windmill sits low on its cliff edge"
	)
	local treeline = (SceneArt.meta :: any).treeline
	assert(
		treeline and treeline.valley >= 40 and treeline.valley <= 60,
		"The valley exports its tree line for the sky-life clip"
	)
end
-- White airliners with red tail fins and contrails cross high over the mountains (1,400 - 5,500 m): the
-- full width in a lane 8-26% down the screen, below the topbar (GuiService:GetGuiInset(), mocked at 58 px),
-- in Scenery's Airliners layer (in front of the cloud sea, behind the cliffs). Never over the village, the
-- foothills or the rising deck.
do
	local layer = roblox.Instance.new("Frame")
	layer.Size = roblox.UDim2.fromOffset(WIDTH, HEIGHT);
	(layer :: any).AbsoluteSize = roblox.Vector2.new(WIDTH, HEIGHT)
	local fly = modules.Planes.create(layer)
	local function airliners(metres: number, seconds: number): number
		local seen = 0
		for _ = 1, seconds * 4 do
			fly(0.25, metres, Bands.restPixels(metres), HEIGHT / 2, false)
			local up = 0
			for _, node in layer:GetChildren() do
				if (node :: GuiObject).Visible then
					up += 1
					local y = (node :: GuiObject).Position.Y.Offset
					assert(
						y >= HEIGHT * 0.08 and y <= HEIGHT * 0.26,
						`Airliners cruise high, 8-26% down the screen ({y / HEIGHT} at {metres} m)`
					)
					local zoom = ((node :: Instance):FindFirstChildOfClass("UIScale") :: UIScale).Scale
					assert(y - 22 * zoom >= 58, "The whole airliner (its tail fin) stays below the topbar")
				end
			end
			assert(up <= 2, "One or two airliners at a time")
			seen = math.max(seen, up)
		end
		return seen
	end
	for _, metres in { 300, 486, 600, 800, 900, 950, 990, 1000, 1200, 1300 } do
		assert(
			airliners(metres, 60) == 0,
			`No airliner over the village, the foothills or the deck at {metres} m`
		)
	end
	for _, metres in { 1500, 2500, 5000 } do
		assert(airliners(metres, 60) >= 1, `Airliners cross the mountains at {metres} m`)
	end
	-- The World flies them in Scenery's Airliners layer, between the cloud sea and the cliffs.
	local liveLayer =
		assert(world.layer:FindFirstChild("Airliners", true), "The World has an airliner layer") :: Frame
	assert(
		liveLayer.Parent and liveLayer.Parent.Name == "MountainWorld",
		"Airliners fly in the mountain world"
	)
	assert(#liveLayer:GetChildren() == 2, "Two pooled airliners")
	local seaZ, cliffZ = math.round(entries.cloudSea.z * 10), math.round(entries.cliffsBack.z * 10)
	assert(
		liveLayer.ZIndex > seaZ and liveLayer.ZIndex < cliffZ,
		"Airliners fly in front of the cloud sea, behind the cliffs"
	)
	airliners(600, 1)
	for _, node in layer:GetChildren() do
		assert(not (node :: GuiObject).Visible, "Dropping back to the village puts every airliner away")
	end
end
local BALLOONS = {
	"balloonCoral",
	"balloonViolet",
	"balloonPastel",
	"balloonA",
	"balloonEmerald",
	"balloonCrimson",
	"balloonAmber",
	"balloonSunrise",
}
local KITES = { "kiteCoral", "kiteCyan", "kiteGold" }
local function pool(container: Instance, name: string): ({ GuiObject }, number)
	local list, visible = {}, 0
	for _, node in container:GetDescendants() do
		if node.Name == name then
			table.insert(list, node :: GuiObject)
			if (node :: GuiObject).Visible then
				visible += 1
			end
		end
	end
	return list, visible
end
local function lifeAt(metres: number, time: number, reduced: boolean): Frame
	sceneryTest.update(World.altitudeToPixels(metres), HEIGHT, time, reduced, 300)
	return assert(testPlanes:FindFirstChild("ValleyLife", true), "The valley has a living sky") :: Frame
end
local life = lifeAt(486, 3, false)
assert(
	life.Visible and life.Parent and life.Parent.Name == "ValleyWorld",
	"Sky life lives in the valley world (under the deck)"
)
for _, name in BALLOONS do
	assert(#pool(life, name) == 1, `{name} balloon is pooled`)
end
for _, name in KITES do
	assert(#pool(life, name) == 1, `{name} kite is pooled`)
end
assert(#pool(life, "KiteTail") >= 3 * 5, "Kites have multi-segment tails")
assert(
	#pool(scenery, "KiteString") + #pool(testPlanes, "KiteString") == 0,
	"Kites fly free: no white strings hang below them"
)
assert(#pool(life, "FlockBird") >= 30, "Seven V-formation flocks (4-6 birds each)")
-- Balloons and flocks keep to the side sky lanes: nothing of theirs ever enters the central play corridor
-- (32-68% of the width: the mascot, prompt card and reveal banner), across a minute of flight.
for _, metres in { 500, 700, 900 } do
	for time = 0, 60, 2.5 do
		local shown = lifeAt(metres, time, false)
		for _, name in
			{
				"balloonCoral",
				"balloonViolet",
				"balloonPastel",
				"balloonA",
				"balloonEmerald",
				"balloonCrimson",
				"balloonAmber",
				"balloonSunrise",
				"FlockBird",
			}
		do
			for _, node in pool(shown, name) do
				if node.Visible then
					local x, w = node.Position.X.Offset, node.Size.X.Offset
					assert(
						x + w / 2 <= WIDTH * 0.32 + 1 or x - w / 2 >= WIDTH * 0.68 - 1,
						`{name} stays out of the central corridor ({x} at {metres} m, t {time})`
					)
				end
			end
		end
	end
end
lifeAt(486, 3, false)
-- The red biplane flies in SkyFront: unclipped, in front of both worlds and every cloud plane (the shared
-- cloud ribbon included), so no cloud wall or seam ever slices it.
local skyFront = assert(testPlanes:FindFirstChild("SkyFront"), "Scenery has a front sky layer") :: Frame
assert(not skyFront.ClipsDescendants, "Nothing in front of the clouds is clipped")
for _, node in testPlanes:GetChildren() do
	if node ~= skyFront and node:IsA("GuiObject") then
		assert(node.ZIndex < skyFront.ZIndex, `SkyFront is above {node.Name}`)
	end
end
assert(
	#pool(life, "Biplane") == 0 and #pool(skyFront, "Biplane") == 1 and #pool(skyFront, "BiplaneTrail") >= 8,
	"One biplane with a dotted trail, in front of the clouds"
)
local valleyCopy = assert(testShown("valley"), "The valley is shown at 486 m")
assert(#pool(valleyCopy, "RiverRipple") >= 20, "20+ river ripples")
assert(#pool(valleyCopy, "RiverSparkle") >= 25, "25+ river sparkles")
assert(
	#pool(valleyCopy, "FallFoam") >= 4 and #pool(valleyCopy, "FallStreak") >= 3,
	"Waterfall foam and falling streaks"
)
assert(select(2, pool(valleyCopy, "RiverRipple")) >= 20, "20+ ripples flow along the river at 486 m")
assert(select(2, pool(valleyCopy, "RiverSparkle")) >= 25, "25+ sparkles glint on the river at 486 m")
assert(skyFront.Visible and select(2, pool(skyFront, "Biplane")) == 1, "The biplane crosses the valley sky")
for time = 0, 30, 1.5 do
	lifeAt(486, time, false)
	local plane = pool(skyFront, "Biplane")[1]
	assert(
		plane.Position.Y.Offset - plane.Size.Y.Offset >= 58,
		"The whole biplane stays below the screen's top edge"
	)
	local centre = (plane.Position.Y.Offset - plane.Size.Y.Offset / 2) / HEIGHT
	assert(
		centre >= 0.15 and centre <= 0.22,
		`The biplane flies high in the open sky (centre {centre} of the screen)`
	)
end
-- It keeps to the village and foothills: still out at 950 m, gone from 1,000 m (before the ribbon and mountains).
for _, metres in { 300, 600, 900, 950 } do
	lifeAt(metres, 3, false)
	assert(skyFront.Visible and select(2, pool(skyFront, "Biplane")) == 1, `The biplane flies at {metres} m`)
end
for _, metres in { 1000, 1050, 1200, 2000, 3000 } do
	lifeAt(metres, 3, false)
	assert(not skyFront.Visible or select(2, pool(skyFront, "Biplane")) == 0, `No biplane at {metres} m`)
end
lifeAt(486, 3, false)
-- Sky life is there through the whole valley climb, and gone (balloons, kites, flocks and the biplane)
-- before 1,000 m: nothing of the valley's sky flies over the mountains.
for metres = 300, 950, 25 do
	local shownLife = lifeAt(metres, 3, false)
	-- Count what is actually in view: visible and at least partly above the tree-line clip.
	local clip = if shownLife.ClipsDescendants then shownLife.Size.Y.Offset else HEIGHT
	local sky = 0
	for _, name in
		{
			"balloonCoral",
			"balloonViolet",
			"balloonPastel",
			"balloonA",
			"balloonEmerald",
			"balloonCrimson",
			"balloonAmber",
			"balloonSunrise",
			"kiteCoral",
			"kiteCyan",
			"kiteGold",
			"FlockBird",
		}
	do
		for _, node in pool(shownLife, name) do
			local top = node.Position.Y.Offset - node.Size.Y.Offset
			if
				node.Visible
				and (node :: ImageLabel).ImageTransparency < 0.9
				and top < clip
				and node.Position.Y.Offset > 0
			then
				sky += 1
			end
		end
	end
	assert(shownLife.Visible and sky >= 2, `The valley sky is alive at {metres} m ({sky})`)
end
assert(
	not lifeAt(200, 3, false).Visible and not lifeAt(1200, 3, false).Visible,
	"Sky life stays inside the valley zone"
)
for _, metres in { 980, 1000, 1500, 3000, 5500, 7900 } do
	for _, time in { 3, 17.5, 41 } do
		lifeAt(metres, time, false)
		for _, name in
			{
				"balloonCoral",
				"balloonViolet",
				"balloonPastel",
				"balloonA",
				"balloonEmerald",
				"balloonCrimson",
				"balloonAmber",
				"balloonSunrise",
				"kiteCoral",
				"kiteCyan",
				"kiteGold",
				"Biplane",
			}
		do
			assert(not testShown(name), `No {name} at {metres} m`)
		end
	end
end
-- Small distant V-flocks wheel over the mountain valleys (~1,000 - 3,200 m), out of the central corridor.
do
	local function mountainBirds(metres: number, time: number): number
		sceneryTest.update(World.altitudeToPixels(metres), HEIGHT, time, false, 300)
		local flocks =
			assert(testPlanes:FindFirstChild("MountainFlocks", true), "Mountain flocks are pooled") :: Frame
		assert(flocks.Parent and flocks.Parent.Name == "MountainBack", "Mountain flocks fly in the far world")
		if not flocks.Visible then
			return 0
		end
		local count = 0
		for _, node in flocks:GetChildren() do
			local bird = node :: ImageLabel
			if bird.Visible and bird.ImageTransparency < 1 then
				count += 1
				local x, w = bird.Position.X.Offset, bird.Size.X.Offset
				assert(
					x + w / 2 <= WIDTH * 0.32 + 1 or x - w / 2 >= WIDTH * 0.68 - 1,
					`Mountain flocks stay out of the central corridor ({x} at {metres} m)`
				)
				local y = bird.Position.Y.Offset
				assert(
					y > 58 and y < HEIGHT * 0.62,
					`Mountain flocks fly in the sky over the valleys ({y} at {metres} m)`
				)
			end
		end
		return count
	end
	assert(#pool(testPlanes, "MountainBird") == 16, "Four small mountain flocks of four")
	for _, metres in { 1100, 2000, 3000 } do
		local most = 0
		for time = 0, 60, 2.5 do
			most = math.max(most, mountainBirds(metres, time))
		end
		assert(most >= 4, `Flocks wheel over the mountains at {metres} m ({most})`)
	end
	for _, metres in { 900, 4000, 6000 } do
		assert(mountainBirds(metres, 3) == 0, `No mountain flocks at {metres} m`)
	end
end
-- Motion runs on the clock, and Reduce Motion holds every element still.
local function snapshot(metres: number, time: number, reduced: boolean): string
	local root = lifeAt(metres, time, reduced)
	local parts = {}
	for _, container in { root, assert(testShown("valley")) } do
		for _, node in container:GetDescendants() do
			if node:IsA("GuiObject") then
				table.insert(parts, `{node.Name}{node.Position}{node.Size}{node.Visible}{node.Rotation}`)
				if node:IsA("ImageLabel") then
					table.insert(parts, tostring(node.ImageRectOffset))
				end
			end
		end
	end
	return table.concat(parts, ";")
end
assert(snapshot(486, 3, false) ~= snapshot(486, 4.5, false), "The valley sky and water animate")
assert(snapshot(486, 3, true) == snapshot(486, 9, true), "Reduce Motion holds the valley sky and water still");
(testRoot :: any).AbsoluteSize = roblox.Vector2.new(WIDTH, HEIGHT)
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
local lastColor = nil
local changes = 0
for altitude = 0, 30000, 250 do
	sceneryTest.update(World.altitudeToPixels(altitude), HEIGHT, 0, true, 300)
	local any = false
	for _, node in testPlanes:GetDescendants() do
		if node:IsA("ImageLabel") and testShown(node.Name) then
			any = true
			break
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

-- The windmill sails and the waterfall are pixel-frame loops parented to the valley plane itself (so they
-- can never drift off their ground), they animate in real time, and Reduce Motion holds them still.
do
	local valleyPixels = World.altitudeToPixels(600)
	sceneryTest.update(valleyPixels, HEIGHT, 5, false, 300)
	local plane = assert(testShown("valley"), "The valley is on screen at 600 m")
	local sails = {}
	for _, child in plane:GetChildren() do
		if child.Name == "WindmillSails" then
			table.insert(sails, child)
		end
	end
	local fall =
		assert(plane:FindFirstChild("Waterfall"), "The waterfall rides on the valley plane") :: ImageLabel
	assert(#sails == 2, "Both windmills' sails ride on the valley plane")
	local before = { (sails[1] :: ImageLabel).ImageRectOffset, fall.ImageRectOffset }
	sceneryTest.update(valleyPixels, HEIGHT, 5.4, false, 300)
	assert((sails[1] :: ImageLabel).ImageRectOffset ~= before[1], "The sails turn")
	assert(fall.ImageRectOffset ~= before[2], "The waterfall falls")
	sceneryTest.update(valleyPixels, HEIGHT, 9, true, 300)
	local held = (sails[1] :: ImageLabel).ImageRectOffset
	sceneryTest.update(valleyPixels, HEIGHT, 12, true, 300)
	assert((sails[1] :: ImageLabel).ImageRectOffset == held, "Reduce Motion holds the sails still")
	-- Locked to the ground: between two altitudes the sails move by exactly the plane's own shift.
	local p1 = plane.Position.Y.Offset
	sceneryTest.update(World.altitudeToPixels(650), HEIGHT, 9, true, 300)
	assert(
		plane.Position.Y.Offset ~= p1 and (sails[1] :: ImageLabel).Parent == plane,
		"The sails climb with their plane"
	)
end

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

-- A climb launch rings once under the pet and the ring is gone within 0.35 s (plus its echo's short lag).
local function descendantsShown(root: Instance, name: string): number
	local count = 0
	for _, child in root:GetDescendants() do
		if child:IsA("GuiObject") and child.Name == name and child.Visible then
			count += 1
		end
	end
	return count
end
-- (WorldAnimator caps a frame at 0.1 s, so the ring clock advances in frames of at most 0.1 s.)
for _ = 1, 4 do
	step(0.1)
end
assert(visibleIn(world.layer, "LaunchRing") == 0, "No launch ring at rest")
world.setAltitude(9000, 1, nil, now - 2)
step(0.05)
local upperSky = assert(scenery:FindFirstChild("UpperSky", true), "The scenery has an upper sky")
assert(descendantsShown(upperSky, "SkyStreak") > 0, "Cirrus wisps still drift below 10,000 m")
assert(descendantsShown(upperSky, "Asteroid") == 0, "No asteroids below 10,000 m")
world.setAltitude(12000, 2, 3, now, 9000, 6)
step(0.02)
assert(visibleIn(world.layer, "LaunchRing") >= 1, "The launch fires a ring under the pet")
for _ = 1, 4 do
	step(0.1)
end
assert(visibleIn(world.layer, "LaunchRing") == 0, "The ring has expanded and faded out")
step(0.3)
assert(not cloudStream.Visible, "No cloud stream once a climb passes 10,000 m")
world.setAltitude(12000, 2, nil, now - 5)
step(0.05)
world.setAltitude(30000, 2, 4, now, 12000, 6)
for _ = 1, 6 do
	step(0.1)
	assert(not cloudStream.Visible, "No clouds above 10,000 m, even on a Sky High climb")
end
assert(visibleIn(airRush, "SpeedStrike") >= 20, "Speed strikes still play in open space")
world.setAltitude(30000, 2, nil, now - 5)
step(0.05)
assert(descendantsShown(upperSky, "Asteroid") > 0, "Asteroid clusters drift in open space")
assert(descendantsShown(upperSky, "StardustWisp") > 0, "Stardust wisps glow in open space")
-- Above 10 km the streak pool is the shooting stars: only one-art-pixel pieces (no long cirrus wisps).
local meteorSeen = false
for _ = 1, 140 do
	step(0.1)
	for _, child in upperSky:GetDescendants() do
		if child:IsA("GuiObject") and child.Name == "SkyStreak" and child.Visible then
			meteorSeen = true
			assert(
				child.Size.Y.Offset <= 8 and child.Size.X.Offset <= 40,
				"Shooting-star pieces, not cirrus wisps"
			)
		end
	end
end
assert(meteorSeen, "Shooting stars glide across the upper sky")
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
world.setAltitude(3000, 2, 3, now, 750, 6)
for _ = 1, 4 do
	step(0.05)
	assert(visibleIn(world.layer, "LaunchRing") == 0, "Reduce Motion never shows the launch ring")
end
world.reset()
step(0.05)
assert(world.currentAltitude.Value == 0 and not dim.Visible, "A new run starts in the undimmed clearing")
quiet()
world.destroy()
assert(render == nil, "Destroy disconnects the render loop")
print(
	`World passed the connected parallax climb, {#marks} milestone crossings, gate pooling and fades, reset and dim easing`
)
