--!strict
-- Shop pet cards (CardArt). Every pet card has a 2 px bevelled trim in a refined version of its climb-tier
-- colour (prismatic for TRUE NOILLIRK, wood-gold for Robux pets) with a soft glow fading down into the card,
-- a tier-tinted rim that brightens when hovered and thickens when selected (never neon cyan), and a nameplate
-- that shows only the pet's name. Regular pets sit on their tier's two-tone gradient (one per tier, muted
-- through the lower tiers, richer from Sky High up, TRUE NOILLIRK's with a prism sheen) and every one carries
-- its own ambient loop, richer tier by tier; the five wanted pets keep their rich scenes, in their tier's
-- palette, and crowns; the prestige Macaw wears a lighter version (a feather crest and an emerald breeze); the
-- Capybara wears its tangerine; all seven ornaments move. The pet art itself is left exactly as Preview drew
-- it. Budgets, motion, Reduce Motion and the off-screen pause too.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2, UDim2, Color3 = roblox.Vector2, roblox.UDim2, roblox.Color3

-- Destroying: keep each instance's handlers so the spec can fire them when it destroys a shelf (lune's own
-- Destroy fires no events).
local onDestroy: { [any]: { () -> () } } = {}
roblox.implementProperty("Instance", "Destroying", function(instance: any)
	return {
		Once = function(_, fn: () -> ())
			onDestroy[instance] = onDestroy[instance] or {}
			table.insert(onDestroy[instance], fn)
		end,
	}
end)
local function destroy(root: Instance)
	local all = root:GetDescendants()
	table.insert(all, root)
	for _, d in all do
		for _, fn in onDestroy[d] or {} do
			fn()
		end
		onDestroy[d] = nil
	end
	root:Destroy()
end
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

local modules: { [string]: any } = {
	["src/client/Sounds"] = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
}
-- The modules' clock: still unless the spec moves it, so the lights ease by exactly the dt they are given.
local clock = 0
local fakeOs = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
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
		env.script, env.require, env.os = module, load, fakeOs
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
local PRESTIGE = { Macaw = true }
-- Moving pieces on a regular card's backdrop, by tier: two or three faint ones low down (the Bumblebee's
-- backlight among them), three to five crisp ones over the tier's breathing backlight on Kite and Cloud Nine,
-- five to eight layered ones over a stronger aura from Jet Stream up. The backlight's gain grows with them.
type Level = { min: number, max: number, aura: boolean, gain: { number }? }
local LEVELS: { [string]: Level } = {
	GROUNDED = { min = 2, max = 3, aura = false },
	TREETOP = { min = 2, max = 3, aura = false },
	KITE = { min = 3, max = 5, aura = true, gain = { 0.9, 1.2 } },
	["CLOUD NINE"] = { min = 3, max = 5, aura = true, gain = { 0.9, 1.2 } },
	["JET STREAM"] = { min = 5, max = 8, aura = true, gain = { 1.3, 2 } },
	["SKY HIGH"] = { min = 5, max = 8, aura = true, gain = { 1.3, 2 } },
	["OVER THE MOON"] = { min = 5, max = 8, aura = true, gain = { 1.3, 2 } },
	["TRUE NOILLIRK"] = { min = 5, max = 8, aura = true, gain = { 1.3, 2 } },
}
-- The wanted pets' scenes stay the richest.
local WANTED_PIECES = 8
-- Each tier's gradient keeps to its hue family (centre, tolerance in degrees); Robux pets are wood-gold.
local TIER_HUES: { [string]: { number } } = {
	GROUNDED = { 218, 12 }, -- steel blue
	TREETOP = { 197, 10 }, -- cyan slate
	KITE = { 158, 12 }, -- emerald slate
	["CLOUD NINE"] = { 35, 10 }, -- amber bronze
	["JET STREAM"] = { 0, 18 }, -- coral to crimson
	["SKY HIGH"] = { 40, 10 }, -- gold amber
	["OVER THE MOON"] = { 290, 40 }, -- magenta to violet
	["TRUE NOILLIRK"] = { 252, 12 }, -- violet indigo
	SPECIAL = { 30, 10 }, -- wood-gold
}
-- The lower tiers stay muted; from Sky High up the gradients turn rich.
local RICH = { ["SKY HIGH"] = true, ["OVER THE MOON"] = true, ["TRUE NOILLIRK"] = true }
-- The wanted pets' scenes keep to their tier's palette: Sky High gold-amber fire, Over The Moon violet and
-- magenta nights, TRUE NOILLIRK's violet nebula and the Robux wood-gold.
local SCENE_HUES: { [string]: { number } } = {
	Phoenix = { 30, 10 },
	VoidCore = { 280, 20 },
	MoonFisher = { 266, 12 },
	NoillirkPrime = { 255, 10 },
	TungTungSahur = { 27, 8 },
}
-- GuiObjects CardArt may add to one card (backdrop, trim, glow, plate, name, ornament, accents), lights
-- excluded: the wanted pets' scenes are rich, the prestige pets' lighter, and every other card light, a little
-- less so tier by tier.
local BUDGET_WANTED, BUDGET_PRESTIGE = 180, 90
local BUDGETS: { [string]: number } = {
	GROUNDED = 60,
	TREETOP = 40,
	KITE = 52,
	["CLOUD NINE"] = 52,
	["JET STREAM"] = 64,
	["SKY HIGH"] = 64,
	["OVER THE MOON"] = 64,
	["TRUE NOILLIRK"] = 64,
}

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

local function rgb(c: Color3): string
	return `{math.round(c.R * 255)},{math.round(c.G * 255)},{math.round(c.B * 255)}`
end

local host = roblox.Instance.new("Frame")
local cards: { { id: string, card: TextButton, backdrop: Frame, def: any } } = {}
local crowned, heaviest, heaviestId, total = 0, 0, "", 0
-- Per tier: the one gradient its cards share. Per wanted pet: its crown's area and its card's GuiObjects.
local tierGradients: { [string]: string } = {}
local crownAreas: { [string]: number } = {}
local faces: { [string]: number } = {}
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
		-- Every band of its sky keeps to its tier's palette.
		local family = SCENE_HUES[id]
		for _, key in ground.Color.Keypoints do
			local h = hsv(key.Value)
			assert(hueGap(h, family[1]) <= family[2], `{id} scene sits in its tier's palette ({h})`)
		end
	else
		assert(calm ~= nil and backdrop:GetChildren()[1] == calm, id .. " sits on its tier's gradient")
		local keys = ground.Color.Keypoints
		assert(#keys == 2 and ground.Rotation == 90, id .. " backdrop is one two-tone vertical gradient")
		-- One gradient per tier, shared by all its cards, in the tier's own hue family.
		local tier = if def.vip then "SPECIAL" else def.rarity
		local pair = rgb(keys[1].Value) .. " " .. rgb(keys[2].Value)
		tierGradients[tier] = tierGradients[tier] or pair
		assert(tierGradients[tier] == pair, `{id} shares its tier's gradient ({pair})`)
		local family = assert(TIER_HUES[tier], `{id}: unknown tier {tier}`)
		for _, key in keys do
			local h = hsv(key.Value)
			assert(hueGap(h, family[1]) <= family[2], `{id} gradient keeps its tier's hue ({h})`)
		end
		local _, topSaturation = hsv(keys[1].Value)
		if RICH[tier] then
			assert(topSaturation >= 0.55, `{id}: the {tier} gradient is rich ({topSaturation})`)
		else
			-- Muted: little chroma (the old bright skies ran 0.6 and up) and no brighter than a dusk sky.
			assert(topSaturation < 0.55, `{id}: the {tier} gradient is muted ({topSaturation})`)
			for _, key in keys do
				local c = key.Value
				local chroma = math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B)
				assert(chroma <= 0.3 and math.max(c.R, c.G, c.B) <= 0.6, `{id} backdrop is muted ({chroma})`)
			end
		end
		assert(
			select(3, hsv(keys[1].Value)) > select(3, hsv(keys[2].Value)),
			id .. " backdrop is lighter on top"
		)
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

	-- Ornaments: crowns on the five wanted pets, the prestige crests and the Capybara's tangerine, each fitting
	-- the crown room.
	local crown = card:FindFirstChild("Crown") :: Frame?
	local ornamented = WANTED[id] or PRESTIGE[id] or id == "Capybara"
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
		crownAreas[id] = crown.Size.X.Offset * crown.Size.Y.Offset
	end

	-- The rim: a subtle 1 px tier tint (stronger on the prestige pets, a full 2 px on the wanted pets) that
	-- brightens on hover and thickens and lightens when selected, staying in the tier's colours.
	local stroke = assert(card:FindFirstChildOfClass("UIStroke"))
	local restThickness = if WANTED[id] then 2 else 1
	local rest = stroke.Transparency
	assert(stroke.Thickness == restThickness, id .. " rim thickness at rest")
	assert(
		if WANTED[id] then rest == 0 elseif PRESTIGE[id] then rest > 0 and rest < 0.3 else rest >= 0.3,
		id .. " rim tint at rest"
	)
	if trimGradient then
		assert(stroke:FindFirstChildOfClass("UIGradient") ~= nil, id .. " rim shimmers like its trim")
	else
		assert(near(stroke.Color, base.BackgroundColor3), id .. " rim is the trim's colour")
	end
	handlers[card].MouseEnter()
	assert(WANTED[id] or stroke.Transparency < rest, id .. " rim brightens on hover")
	if crown then
		local scale = assert(crown:FindFirstChildOfClass("UIScale"))
		if id == "Capybara" or PRESTIGE[id] then
			Preview.update(0.3)
			assert(scale.Scale > 1 and scale.Scale <= 1.07, id .. " ornament pulses gently while lit")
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
	local budget = if WANTED[id]
		then BUDGET_WANTED
		elseif PRESTIGE[id] then BUDGET_PRESTIGE
		else assert(BUDGETS[def.rarity], `{id}: no budget for {def.rarity}`)
	assert(added <= budget, `{id} card face uses {added} GuiObjects (budget {budget})`)
	faces[id] = added
	total += added
	if added > heaviest then
		heaviest, heaviestId = added, id
	end
	table.insert(cards, { id = id, card = card, backdrop = backdrop, def = def })
end
assert(crowned == 7, "the five wanted pets wear crowns, the Macaw its crest and the Capybara its tangerine")
-- The prestige treatment is the lighter one: a smaller ornament on a lighter card than any wanted pet's.
for id in PRESTIGE do
	for wantedId in WANTED do
		assert(crownAreas[id] < crownAreas[wantedId], `{id} crest is smaller than the {wantedId} crown`)
		assert(faces[id] < faces[wantedId], `{id} card is lighter than the {wantedId} card`)
	end
end
-- Each tier has its own gradient.
local seenGradients: { [string]: string } = {}
for tier, pair in tierGradients do
	assert(not seenGradients[pair], `{tier} and {seenGradients[pair]} share a gradient`)
	seenGradients[pair] = tier
end

-- Motion: no card holds still. Over twelve seconds every regular card's backdrop moves its own pieces, as many
-- as its tier calls for (over the tier's breathing backlight from Kite up), the wanted scenes and their accents
-- move more, and all seven ornaments move. A snapshot records what a player sees: a hidden piece (or one inside
-- a hidden group) is just "hidden", whatever it last held.
local function shown(d: Instance, root: Instance): boolean
	local p: Instance? = d
	while p and p ~= root do
		if p:IsA("GuiObject") and not (p :: GuiObject).Visible then
			return false
		end
		p = p.Parent
	end
	return true
end
local function snapshot(root: Instance?): { [Instance]: string }
	local state = {}
	local function take(d: Instance, card: Instance)
		if (d:IsA("GuiObject") or d:IsA("UIStroke") or d:IsA("UIGradient")) and not shown(d, card) then
			state[d] = "hidden"
		elseif d:IsA("GuiObject") then
			state[d] = tostring(d.Position)
				.. tostring(d.Size)
				.. tostring(d.Rotation)
				.. tostring(d.BackgroundTransparency)
				.. tostring(d.BackgroundColor3)
		elseif d:IsA("UIStroke") then
			state[d] = tostring(d.Transparency) .. tostring(d.Thickness)
		elseif d:IsA("UIGradient") then
			state[d] = tostring(d.Rotation) .. tostring(d.Offset)
		end
	end
	if root then
		for _, d in root:GetDescendants() do
			take(d, root)
		end
	else
		for _, entry in cards do
			for _, d in entry.card:GetDescendants() do
				take(d, entry.card)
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
local moved: { [Instance]: boolean } = {}
local previous = snapshot()
for _ = 1, 48 do
	Preview.update(0.25)
	local now = snapshot()
	for instance, value in now do
		if previous[instance] ~= value then
			moved[instance] = true
		end
	end
	previous = now
end
-- A piece moves when it or any part of it does.
local function moves(piece: Instance): boolean
	if moved[piece] then
		return true
	end
	for _, d in piece:GetDescendants() do
		if moved[d] then
			return true
		end
	end
	return false
end
-- Per tier: the fewest and most moving pieces on its regular cards.
local tierPieces: { [string]: { number } } = {}
for _, entry in cards do
	local id, def = entry.id, entry.def
	local pieces, aura = 0, nil :: Instance?
	local layers = { entry.backdrop, entry.card:FindFirstChild("Accent") }
	for _, layer in layers do
		for _, child in (layer :: Instance):GetChildren() do
			if child.Name == "Aura" then
				aura = child
			elseif child.Name ~= "Calm" and moves(child) then
				pieces += 1
			end
		end
	end
	if WANTED[id] then
		assert(pieces >= WANTED_PIECES, `{id} scene stays rich ({pieces} moving pieces)`)
	else
		assert(aura == nil or moves(aura :: Instance), id .. " backlight breathes")
		local level = assert(LEVELS[def.rarity], `{id}: no level for {def.rarity}`)
		if PRESTIGE[id] then
			assert(aura ~= nil, id .. " prestige card has its backlight")
			assert(
				pieces > level.max and pieces <= LEVELS["JET STREAM"].max,
				`{id} prestige card is a touch richer than its tier ({pieces} moving pieces)`
			)
		elseif level.aura then
			assert(aura ~= nil, `{id} carries its tier's backlight`)
			assert(
				pieces >= level.min and pieces <= level.max,
				`{id} moves {pieces} pieces ({level.min} to {level.max} on {def.rarity})`
			)
			local gain = (aura :: Instance):GetAttribute("Gain") :: number
			local range = level.gain :: { number }
			assert(gain >= range[1] and gain <= range[2], `{id} backlight gain {gain} suits {def.rarity}`)
		else
			local count = pieces + (if aura then 1 else 0)
			assert(
				count >= level.min and count <= level.max,
				`{id} moves {count} faint pieces ({level.min} to {level.max} on {def.rarity})`
			)
			pieces = count
		end
		if not PRESTIGE[id] then
			local seen = tierPieces[def.rarity] or { pieces, pieces }
			tierPieces[def.rarity] = { math.min(seen[1], pieces), math.max(seen[2], pieces) }
		end
	end
	local crown = entry.card:FindFirstChild("Crown")
	if crown then
		assert(moves(crown), id .. " ornament moves")
	end
end

-- Reduce Motion: Preview straightens the portraits on the first frame, then nothing moves; every card rests on
-- the same frame however long it had been running.
Screen.reduceMotion = true
Preview.update(0.1)
local still = snapshot()
Preview.update(0.37)
Preview.update(0.41)
assert(changes(still, snapshot()) == 0, "Reduce Motion holds every card still")
Screen.reduceMotion = false
Preview.update(1.7)
Preview.update(2.9)
assert(changes(still, snapshot()) > 0, "motion returns when Reduce Motion is off")
Screen.reduceMotion = true
Preview.update(0.1)
assert(changes(still, snapshot()) == 0, "Reduce Motion rests every card on the same frame")
Screen.reduceMotion = false
destroy(host)

-- Off screen: Preview skips cards scrolled out of their shelf, so their loops pause, and a card deselected
-- while away comes back with its light settled, never stuck mid-fade.
local thunder: any = nil
for _, def in Config.Mascots do
	if def.id == "Thundercloud" then
		thunder = def
	end
end
local shelfHost = roblox.Instance.new("Frame")
local shelf = roblox.Instance.new("ScrollingFrame")
shelf.Parent = shelfHost
local away = roblox.Instance.new("TextButton")
away.Size = UDim2.fromOffset(92, 96)
away.Text = ""
roblox.Instance.new("UIStroke").Parent = away
away.Parent = shelf
local awayArt = Preview.addMascotTile(away, shelfHost, thunder.id)
local awayCard = CardArt.decorate(away, shelfHost, thunder, awayArt)
local awayRoots = { assert(away:FindFirstChild("Backdrop")), assert(awayArt:FindFirstChildWhichIsA("Frame")) }
local awayGlow = assert(away:FindFirstChild("TierGlow")) :: Frame
local shelfAny: any = shelf
shelfAny.AbsolutePosition = Vector2.zero
shelfAny.AbsoluteSize = Vector2.new(400, 120)
local function scrollTo(x: number)
	for _, root in awayRoots do
		(root :: any).AbsolutePosition = Vector2.new(x, 10)
	end
end
scrollTo(40)
Preview.update(0.1)
local awayRest = awayGlow.BackgroundTransparency
awayCard.select(true)
Preview.update(0.5)
assert(awayGlow.BackgroundTransparency < awayRest - 0.15, "the selected card lights up")
scrollTo(-600)
awayCard.select(false)
local paused = snapshot(away)
for _ = 1, 4 do
	clock += 0.5
	Preview.update(0.5)
end
assert(changes(paused, snapshot(away)) == 0, "a card scrolled out of view pauses")
scrollTo(40)
clock += 1 / 60
Preview.update(1 / 60)
assert(
	math.abs(awayGlow.BackgroundTransparency - awayRest) < 0.01,
	"a card deselected while away comes back settled, not mid-fade"
)
clock += 0.1
Preview.update(0.1)
assert(changes(paused, snapshot(away)) > 0, "it picks up its loop again on screen")
destroy(shelfHost)

local tiers = {}
for _, tier in
	{
		"GROUNDED",
		"TREETOP",
		"KITE",
		"CLOUD NINE",
		"JET STREAM",
		"SKY HIGH",
		"OVER THE MOON",
		"TRUE NOILLIRK",
	}
do
	local range = tierPieces[tier]
	if range then
		table.insert(tiers, `{tier} {range[1]}-{range[2]}`)
	end
end
print(
	`CardArt verified for {#Config.Mascots} pets: tier gradients and rich scenes, 2 px trims and glows, tier `
		.. `rims, name-only plates, 7 moving ornaments, the Macaw prestige card, a loop on every card (moving `
		.. `pieces: {table.concat(tiers, ", ")}), Reduce Motion rest frames and the off-screen pause ({total} `
		.. `GuiObjects; heaviest {heaviestId}: {heaviest})`
)
