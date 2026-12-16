--!strict
-- Shop pet cards (CardArt). Every pet card has a 2 px bevelled trim in a refined version of its climb-tier
-- colour (prismatic for TRUE NOILLIRK, wood-gold for Robux pets) with a soft glow fading down into the card,
-- a tier-tinted rim that brightens when hovered and thickens when selected (never neon cyan), and a nameplate
-- that shows only the pet's name. Regular pets sit on calm, muted two-tone gradients and eight of them carry
-- their own ambient loop; the five wanted pets keep their rich scenes and crowns; the Capybara wears its
-- tangerine. The pet art itself is left exactly as Preview drew it. Budgets, motion and Reduce Motion too.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2, UDim2, Color3 = roblox.Vector2, roblox.UDim2, roblox.Color3

roblox.implementProperty("Instance", "Destroying", function()
	return { Once = function() end }
end)
-- GuiObject signals the card connects to: keep each card's handlers so the spec can fire them.
local handlers: { [any]: { [string]: () -> () } } = {}
for _, signal in { "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" } do
	roblox.implementProperty("GuiObject", signal, function(instance: any)
		return {
			Connect = function(_, fn: () -> ())
				handlers[instance] = handlers[instance] or {}
				handlers[instance][signal] = fn
			end,
		}
	end)
end

-- Arcade is 0.6 em per character (measured in Studio).
local services: { [string]: any } = {
	TextService = {
		GetTextSize = function(_, text: string, size: number)
			return Vector2.new(#text * size * 0.6, size)
		end,
	},
	-- Tweens jump straight to their goal.
	TweenService = {
		Create = function(_, instance: any, _info: any, goal: { [string]: any })
			return {
				Play = function()
					for key, value in goal do
						instance[key] = value
					end
				end,
				Cancel = function() end,
				Completed = { Once = function() end },
			}
		end,
	},
}

local modules: { [string]: any } = { ["src/client/Sounds"] = {} }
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
		env.script, env.require = module, load
		env.TweenInfo = {
			new = function(...)
				return { ... }
			end,
		}
		env.game = {
			GetService = function(_, name: string)
				local shared = node("src/shared")
				return services[name]
					or {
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
		local file = if fs.isDir(path) then path .. "/init.luau" else path .. ".luau"
		modules[path] = luau.load(fs.readFile(file), { debugName = path, environment = env })()
	end
	return modules[path]
end

local Config = load(node("src/shared/Config"))
local Catalog = load(node("src/shared/Catalog"))
local Theme = load(node("src/shared/Theme"))
local Preview = load(node("src/client/Preview"))
local Screen = load(node("src/client/Screen"))
local CardArt = load(node("src/client/CardArt"))

local WANTED =
	{ Phoenix = true, VoidCore = true, MoonFisher = true, NoillirkPrime = true, TungTungSahur = true }
-- The calm cards that carry an ambient loop of their own.
local LOOPED = {
	Ladybug = true,
	Bumblebee = true,
	Balloon = true,
	Monarch = true,
	MossTurtle = true,
	RedBalloon = true,
	SolarKoi = true,
	JellyPuff = true,
}
-- GuiObjects CardArt may add to one card (backdrop, trim, glow, plate, name, ornament, accents), lights
-- excluded: the wanted pets' scenes are rich, every other card stays light.
local BUDGET_WANTED, BUDGET_CALM = 170, 50

local function guiCount(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			n += 1
		end
	end
	return n
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

-- Hue in degrees, saturation and value.
local function hsv(c: Color3): (number, number, number)
	local r, g, b = c.R, c.G, c.B
	local high, low = math.max(r, g, b), math.min(r, g, b)
	local d = high - low
	local h = 0
	if d > 0 then
		if high == r then
			h = ((g - b) / d) % 6
		elseif high == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
	end
	return h * 60, if high > 0 then d / high else 0, high
end

local function hueGap(a: number, b: number): number
	local d = math.abs(a - b) % 360
	return math.min(d, 360 - d)
end

local host = roblox.Instance.new("Frame")
local cards: { { id: string, card: TextButton, backdrop: Frame } } = {}
local crowned, heaviest, heaviestId, total = 0, 0, "", 0
for _, def in Config.Mascots do
	local id: string = def.id
	local card = roblox.Instance.new("TextButton")
	card.Size = UDim2.fromOffset(92, 96)
	card.Text = ""
	roblox.Instance.new("UIStroke").Parent = card
	card.Parent = host
	local art = Preview.addMascotTile(card, host, id)
	-- Nothing is laid out here: the Moon Fisher's lure tracker reads a zero size and waits.
	for _, d in art:GetDescendants() do
		if d.Name == "Lure" then
			(d :: any).AbsoluteSize = Vector2.zero
		end
	end
	local before = guiCount(card)
	local artPixels = guiCount(art)
	local decoration = CardArt.decorate(card, host, def, art)
	assert(guiCount(art) == artPixels, id .. ": the pet's own art is untouched")

	assert(CardArt.hasBackdrop(id), id .. " has its own backdrop")
	local backdrop = assert(card:FindFirstChild("Backdrop"), id .. " has a backdrop frame") :: Frame
	-- Preview.update reads where each animated root is on screen.
	for _, root in { backdrop, assert(art:FindFirstChildWhichIsA("Frame")) } do
		(root :: any).AbsolutePosition = Vector2.zero
	end
	assert(backdrop.ClipsDescendants, id .. " backdrop clips its scene")
	-- The backdrop's top colour: the first band of a scene, or the top of a calm gradient.
	local ground =
		assert(backdrop:GetChildren()[1]:FindFirstChildOfClass("UIGradient"), id .. " backdrop fill")
	local topColor = ground.Color.Keypoints[1].Value
	local calm = backdrop:FindFirstChild("Calm") :: Frame?
	if WANTED[id] then
		assert(calm == nil and #backdrop:GetChildren() >= 6, id .. " keeps its rich scene")
	else
		assert(calm ~= nil and backdrop:GetChildren()[1] == calm, id .. " sits on a calm gradient")
		local keys = ground.Color.Keypoints
		assert(#keys == 2 and ground.Rotation == 90, id .. " backdrop is one two-tone vertical gradient")
		-- Muted: little chroma (the old bright skies ran 0.6 and up) and no brighter than a dusk sky.
		for _, key in keys do
			local c = key.Value
			local chroma = math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B)
			assert(chroma <= 0.35 and math.max(c.R, c.G, c.B) <= 0.7, `{id} backdrop is muted ({chroma})`)
		end
		assert(
			select(3, hsv(keys[1].Value)) > select(3, hsv(keys[2].Value)),
			id .. " backdrop is lighter on top"
		)
		-- Low clutter: just the gradient, plus a few small pieces on the eight looped cards.
		local pieces = guiCount(backdrop)
		assert(pieces <= (if LOOPED[id] then 24 else 1), `{id} backdrop stays uncluttered ({pieces} pieces)`)
	end

	-- Only the name: no tier words, prices or perks on the card face.
	local texts = {}
	for _, d in card:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and (d :: TextLabel).Text ~= "" then
			table.insert(texts, d :: TextLabel)
		end
	end
	assert(#texts == 1 and texts[1].Name == "ItemName", id .. " card shows only its name")
	local name = texts[1]
	assert(name.Text == def.name, id .. " nameplate reads the pet's name")
	assert(name.Font == Theme.Title, id .. " name uses the pixel font")
	assert(
		#def.name * name.TextSize * 0.6 <= 88 and name.TextSize >= 9,
		id .. " name fits the plate on one line"
	)
	assert(name.Position.Y.Offset >= Preview.PetTile.plateTop, id .. " name sits on the nameplate")

	-- The trim: the tier colour with a 1 px bevel highlight, showing 2 px above the backdrop's own colour.
	local trim = assert(card:FindFirstChild("TierTrim"), id .. " has a tier trim") :: Frame
	local base = assert(trim:FindFirstChild("Base"), id .. " trim colour") :: Frame
	local bevel = assert(trim:FindFirstChild("Bevel"), id .. " trim bevel") :: Frame
	local cap = assert(trim:FindFirstChild("Cap"), id .. " trim cap") :: Frame
	assert(near(cap.BackgroundColor3, topColor), id .. " trim sits right on the backdrop's colour")
	local solidAt = 1
	for _, key in assert(cap:FindFirstChildOfClass("UIGradient")).Transparency.Keypoints do
		if key.Value < 0.5 then
			solidAt = key.Time
			break
		end
	end
	local shown = solidAt * cap.Size.Y.Offset
	assert(shown >= 1.9 and shown <= 2.1, `{id} trim is 2 px ({shown})`)
	assert(cap.Size.Y.Offset > backdrop.Position.Y.Offset, id .. " trim layers reach the backdrop")
	local bevelKeys = assert(bevel:FindFirstChildOfClass("UIGradient")).Transparency.Keypoints
	assert(
		bevelKeys[1].Value < 1 and bevelKeys[3].Value == 1 and bevelKeys[3].Time * bevel.Size.Y.Offset <= 1.1,
		id .. " bevel lights only the trim's top pixel row"
	)
	local trimGradient = base:FindFirstChildOfClass("UIGradient")
	if def.vip then
		local h, s = hsv(assert(trimGradient, id .. " Robux trim").Color.Keypoints[1].Value)
		assert(h >= 22 and h <= 40 and s >= 0.4, id .. " Robux trim is wood-gold")
	elseif Catalog.prismatic(def.rarity) then
		local keys = assert(trimGradient, id .. " TRUE NOILLIRK trim").Color.Keypoints
		assert(
			#keys == 3
				and hueGap(hsv(keys[1].Value), 45) <= 8
				and hueGap(hsv(keys[2].Value), 329) <= 10
				and hueGap(hsv(keys[3].Value), 197) <= 10,
			id .. " TRUE NOILLIRK trim is a gold-magenta-cyan prism"
		)
	else
		assert(trimGradient == nil, id .. " trim is one colour")
		local tierHue, tierSaturation = hsv(Catalog.color(def.rarity))
		local h, s = hsv(base.BackgroundColor3)
		assert(hueGap(h, tierHue) <= 12, id .. " trim keeps its tier's hue")
		assert(s <= tierSaturation + 0.001, id .. " trim is a softened version of its tier colour")
	end

	-- The glow: over the scene and under the pet, strongest right under the trim, fading smoothly to nothing.
	local glow = assert(card:FindFirstChild("TierGlow"), id .. " has a tier glow") :: Frame
	assert(
		glow.ZIndex > backdrop.ZIndex and glow.ZIndex < art.ZIndex,
		id .. " glow lies between scene and pet"
	)
	local fade = assert(glow:FindFirstChildOfClass("UIGradient"))
	local keys = fade.Transparency.Keypoints
	local strongest = 1
	for i, key in keys do
		if key.Value < keys[strongest].Value then
			strongest = i
		end
	end
	assert(fade.Rotation == 90 and keys[1].Value == 1, id .. " glow is clear over the trim")
	assert(keys[strongest].Time * glow.Size.Y.Offset <= 2.1, id .. " glow starts right under the trim")
	for i = strongest + 1, #keys do
		assert(keys[i].Value >= keys[i - 1].Value, id .. " glow only fades going down")
	end
	assert(keys[#keys].Value == 1, id .. " glow fades to nothing")
	local glowRest = glow.BackgroundTransparency
	assert(glowRest >= 0.5, id .. " glow is subtle at rest")

	-- Ornaments: crowns on the five wanted pets and the Capybara's tangerine, each fitting the crown room.
	local crown = card:FindFirstChild("Crown") :: Frame?
	local ornamented = WANTED[id] or id == "Capybara"
	assert(
		(crown ~= nil) == (ornamented == true),
		id .. (if ornamented then " wears" else " has no") .. " ornament"
	)
	if crown then
		crowned += 1
		assert(
			crown.Size.Y.Offset - crown.Position.Y.Offset <= CardArt.CROWN_ROOM,
			id .. " ornament fits the crown room"
		)
		assert(crown.Position.Y.Offset > 0, id .. " ornament rests on the trim")
	end

	-- The rim: a subtle 1 px tier tint (a full 2 px on the wanted pets) that brightens on hover and thickens
	-- and lightens when selected, staying in the tier's colours.
	local stroke = assert(card:FindFirstChildOfClass("UIStroke"))
	local restThickness = if WANTED[id] then 2 else 1
	local rest = stroke.Transparency
	assert(stroke.Thickness == restThickness, id .. " rim thickness at rest")
	assert(if WANTED[id] then rest == 0 else rest >= 0.3, id .. " rim tint at rest")
	if trimGradient then
		assert(stroke:FindFirstChildOfClass("UIGradient") ~= nil, id .. " rim shimmers like its trim")
	else
		assert(near(stroke.Color, base.BackgroundColor3), id .. " rim is the trim's colour")
	end
	handlers[card].MouseEnter()
	assert(WANTED[id] or stroke.Transparency < rest, id .. " rim brightens on hover")
	if crown then
		local scale = assert(crown:FindFirstChildOfClass("UIScale"))
		if id == "Capybara" then
			Preview.update(0.3)
			assert(scale.Scale > 1 and scale.Scale <= 1.07, id .. " tangerine pulses gently while lit")
		else
			assert(scale.Scale > 1, id .. " crown pops on hover")
		end
	end
	handlers[card].MouseLeave()
	assert(
		stroke.Transparency == rest and stroke.Thickness == restThickness,
		id .. " rim settles after hover"
	)
	decoration.select(true)
	assert(
		stroke.Thickness == restThickness + 1 and stroke.Transparency == 0,
		id .. " selection brightens and thickens the rim"
	)
	assert(not near(stroke.Color, Theme.LobbyCyan), id .. " selection keeps the tier's colours")
	assert(card:FindFirstChild("PulseRing") ~= nil, id .. " selection pulses a ring out from the frame")
	assert(card:FindFirstChild("LineGlow") == nil, id .. " no light band floats above the card")
	Preview.update(0.5)
	assert(glow.BackgroundTransparency <= glowRest - 0.15, id .. " selection brightens the trim's glow")
	decoration.select(false)
	assert(
		stroke.Thickness == restThickness and stroke.Transparency == rest,
		id .. " rim returns after deselection"
	)
	Preview.update(0.5)
	assert(math.abs(glow.BackgroundTransparency - glowRest) < 0.01, id .. " glow settles after deselection")

	local lights = 0
	lights += 1 + guiCount(assert(card:FindFirstChild("PulseRing")))
	for _, d in card:GetChildren() do
		if d.Name == "Spark" then
			assert(WANTED[id], id .. " only the wanted pets burst with sparkles")
			lights += 1
		end
	end
	local added = guiCount(card) - before - lights
	local budget = if WANTED[id] then BUDGET_WANTED else BUDGET_CALM
	assert(added <= budget, `{id} card face uses {added} GuiObjects (budget {budget})`)
	total += added
	if added > heaviest then
		heaviest, heaviestId = added, id
	end
	table.insert(cards, { id = id, card = card, backdrop = backdrop })
end
assert(crowned == 6, "the five wanted pets wear crowns and the Capybara its tangerine")

-- Motion: the wanted scenes and the eight loops move, the other calm backdrops hold still, and Reduce Motion
-- holds everything still.
local function snapshot(): { [Instance]: string }
	local state = {}
	for _, entry in cards do
		for _, d in entry.card:GetDescendants() do
			if d:IsA("GuiObject") then
				state[d] = tostring(d.Position)
					.. tostring(d.Visible)
					.. tostring(d.Size)
					.. tostring(d.Rotation)
					.. tostring(d.BackgroundTransparency)
					.. tostring(d.BackgroundColor3)
			elseif d:IsA("UIStroke") then
				state[d] = tostring(d.Transparency) .. tostring(d.Thickness)
			end
		end
	end
	return state
end
local function changes(a: { [Instance]: string }, b: { [Instance]: string }): number
	local n = 0
	for instance, value in a do
		if b[instance] ~= value then
			n += 1
		end
	end
	return n
end
Screen.reduceMotion = false
local first = snapshot()
Preview.update(0.37)
Preview.update(0.41)
local after = snapshot()
for _, entry in cards do
	local moved = 0
	for _, d in entry.backdrop:GetDescendants() do
		if first[d] ~= after[d] then
			moved += 1
		end
	end
	if WANTED[entry.id] or LOOPED[entry.id] then
		assert(moved > 0, entry.id .. " backdrop animates")
	else
		assert(moved == 0, entry.id .. " calm backdrop holds still")
	end
end
-- Reduce Motion: Preview straightens the portraits on the first frame, then nothing moves.
Screen.reduceMotion = true
Preview.update(0.1)
local still = snapshot()
Preview.update(0.37)
Preview.update(0.41)
assert(changes(still, snapshot()) == 0, "Reduce Motion holds every card still")
host:Destroy()

print(
	`CardArt verified for {#Config.Mascots} pets: calm and rich backdrops, 2 px trims and glows, tier rims, `
		.. `name-only plates, 6 ornaments, 8 loops and Reduce Motion ({total} GuiObjects; heaviest {heaviestId}: {heaviest})`
)
