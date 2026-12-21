--!strict
-- Noillirk shelf pet cards. Every pet card is a rounded 16-bit face: a slim bevelled trim in its climb-tier
-- colour that glows softly down into the card, a matching rim, a backdrop behind the portrait and a dark
-- nameplate that carries only the pet's name. Regular pets sit on their climb tier's two-tone gradient, calm
-- through the lower tiers and richer from Sky High up (TRUE NOILLIRK's with a slow prism sheen), so the shelf
-- reads its value from left to right, and every one of them carries its own ambient loop that grows with its
-- tier: two or three faint, slow touches on Grounded and Treetop; crisp motes over a breathing backlight in the
-- tier's tint on Kite and Cloud Nine; layered sparks, streaks and a stronger aura from Jet Stream up. The five
-- most wanted pets (Phoenix, Void Core, Moon Fisher, Noillirk Prime, Tung-Tung Sahur) keep rich animated scenes
-- in their tier's palette, a crowning ornament and an accent around the portrait, so they stand out as the
-- goals. The prestige Macaw wears a lighter version (a feather crest and an emerald breeze full of feathers),
-- and the starter Capybara its tangerine; all seven ornaments move. Hovering or selecting a card brightens its
-- rim and glow, and Reduce Motion stills every card on one rest frame. The pets themselves are drawn by Preview
-- and never changed here.

local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Theme = require(Shared.Theme)
local Preview = require(script.Parent.Preview)
local Screen = require(script.Parent.Screen)

local CardArt = {}

-- One art pixel is P x P screen pixels. The backdrop fills the card from TOP px down to the nameplate:
-- W x H art pixels (92 x 72 px).
local P = 2
local W, H = 46, 36
local CARD_WIDTH, CARD_HEIGHT = 92, 96
local TOP = 4
-- The top edge is drawn with card-shaped layers EDGE px tall, so their top corners round like the card's:
-- a TRIM px bevelled trim in the tier colour, then the backdrop's own top colour down to the backdrop.
local EDGE = 12
local TRIM = 2
local CORNER = UDim.new(0, 6)
-- The tier glow fades from under the trim over GLOW px. Its frame transparency at rest and when lit.
local GLOW = 24
local GLOW_REST, GLOW_LIT = 0.62, 0.38
-- Card loops redraw at most this often (seconds); `staggered` alternates new cards between the two frames.
local DRAW_STEP = 1 / 30
local staggered = false
-- Regular pets' rims at rest and on hover (transparency); prestige rims rest stronger and the wanted pets'
-- rims are always full.
local RIM_REST, RIM_HOVER = 0.5, 0.12
local RIM_PRESTIGE = 0.2
local PLATE_TOP = Preview.PetTile.plateTop
local NAME_TOP = Preview.PetTile.nameTop
-- The shelf pads its top by this much so the ornaments fit above their cards.
CardArt.CROWN_ROOM = 18
-- How far an ornament's base sinks into its card, resting on the trim.
local CROWN_SEAT = 2
CardArt.PLATE = Color3.fromHex("#0E1526")
local WHITE = Color3.new(1, 1, 1)
-- Refined climb-tier colours for the trim, glow and rim: the tier hues, evened out so none of them shouts.
local TIER_COLORS: { [string]: Color3 } = {
	GROUNDED = Color3.fromHex("#7795D4"),
	TREETOP = Color3.fromHex("#52BBE5"),
	KITE = Color3.fromHex("#49C587"),
	["CLOUD NINE"] = Color3.fromHex("#EBAB4C"),
	["JET STREAM"] = Color3.fromHex("#E9695D"),
	["SKY HIGH"] = Color3.fromHex("#EFC74D"),
	["OVER THE MOON"] = Color3.fromHex("#E067A5"),
}
-- The breathing backlight behind the pets from Kite up (rim, centre): a lighter tint of the tier's own hue, so
-- it reads as light on the tier's gradient.
local AURAS: { [string]: { string } } = {
	KITE = { "#46C487", "#D2F7E2" },
	["CLOUD NINE"] = { "#E8A64A", "#FFE7BD" },
	["JET STREAM"] = { "#F07B6E", "#FFD9CF" },
	["SKY HIGH"] = { "#F2C14E", "#FFF0BF" },
	["OVER THE MOON"] = { "#E070B0", "#FFD3EE" },
	["TRUE NOILLIRK"] = { "#9C8CFF", "#F1E9FF" },
}
-- TRUE NOILLIRK: a prism of gold, magenta and cyan that shimmers along the trim and rim.
local PRISM_COLORS = { Color3.fromHex("#F2CB54"), Color3.fromHex("#E670AD"), Color3.fromHex("#5DC1E9") }
local PRISM = ColorSequence.new({
	ColorSequenceKeypoint.new(0, PRISM_COLORS[1]),
	ColorSequenceKeypoint.new(0.5, PRISM_COLORS[2]),
	ColorSequenceKeypoint.new(1, PRISM_COLORS[3]),
})
-- Robux pets: warm wood-gold with a sheen that slides along the trim and rim.
local WOOD = Color3.fromHex("#D3985A")
local WOOD_SHEEN = Color3.fromHex("#F6DE8D")
local WOOD_LINE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WOOD),
	ColorSequenceKeypoint.new(0.38, WOOD),
	ColorSequenceKeypoint.new(0.5, WOOD_SHEEN),
	ColorSequenceKeypoint.new(0.62, WOOD),
	ColorSequenceKeypoint.new(1, WOOD),
})
local NAME_PRISM = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FFE27A")),
	ColorSequenceKeypoint.new(0.3, Color3.fromHex("#FFF3C4")),
	ColorSequenceKeypoint.new(0.55, Color3.fromHex("#F9A8D4")),
	ColorSequenceKeypoint.new(0.8, Color3.fromHex("#A5E8FF")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#FFE27A")),
})
local FADE_ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})
-- The bevel: a highlight over the trim's top pixel row only.
local BEVEL_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.45),
	NumberSequenceKeypoint.new(1 / EDGE, 0.45),
	NumberSequenceKeypoint.new(1 / EDGE + 0.001, 1),
	NumberSequenceKeypoint.new(1, 1),
})
-- The cap: clear over the trim, then solid.
local CAP_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(TRIM / EDGE, 1),
	NumberSequenceKeypoint.new(TRIM / EDGE + 0.001, 0),
	NumberSequenceKeypoint.new(1, 0),
})
-- The glow: clear over the trim, strongest right under it, then fading smoothly to nothing.
local GLOW_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(TRIM / GLOW, 1),
	NumberSequenceKeypoint.new(TRIM / GLOW + 0.001, 0),
	NumberSequenceKeypoint.new(0.35, 0.6),
	NumberSequenceKeypoint.new(0.65, 0.88),
	NumberSequenceKeypoint.new(1, 1),
})
-- A wind arc: only the top (or bottom) of its ellipse shows, fading out down the sides.
local ARC_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.25, 1),
	NumberSequenceKeypoint.new(1, 1),
})
-- A streak's tail: clear at its back end, full at its head.
local TAIL_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(1, 0),
})
-- The TRUE NOILLIRK sheen: soft gold, rose and sky light across a band with feathered edges.
local SHEEN_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FFE27A")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#F9A8D4")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#A5E8FF")),
})
local SHEEN_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.25, 0),
	NumberSequenceKeypoint.new(0.75, 0),
	NumberSequenceKeypoint.new(1, 1),
})
local RIM_EASE = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- The pets players chase most: these keep rich scenes and wear crowns.
CardArt.WANTED =
	{ Phoenix = true, VoidCore = true, MoonFisher = true, NoillirkPrime = true, TungTungSahur = true }
-- Prestige pets, priced above their tier: a lighter version of the wanted pets' treatment.
CardArt.PRESTIGE = { Macaw = true }
local NAME_COLORS: { [string]: string } = {
	Phoenix = "#FFF1C2",
	VoidCore = "#FFD6F0",
	MoonFisher = "#FFF3B8",
	NoillirkPrime = "#FFFFFF",
	TungTungSahur = "#F4C98F",
	Macaw = "#DDF6E6",
}
local NAME_COLOR = "#F3EEDF"

type Anim = (t: number) -> ()
type Lights = { ring: Frame, ringScale: UIScale, ringStroke: UIStroke, sparks: { Frame } }

-- "wood" for Robux pets, "prism" for TRUE NOILLIRK, otherwise "solid" in the tier's refined colour.
function CardArt.style(def: any): (string, Color3)
	if def.vip then
		return "wood", WOOD
	elseif Catalog.prismatic(def.rarity) then
		return "prism", PRISM_COLORS[1]
	end
	return "solid", TIER_COLORS[def.rarity] or Catalog.color(def.rarity)
end

local function color(c: any): Color3
	return if typeof(c) == "Color3" then c else Color3.fromHex(c)
end

local function wave(t: number, rate: number, phase: number): number
	return 0.5 + 0.5 * math.sin(t * rate + phase)
end

-- A rectangle in art pixels; no colour makes an invisible group.
local function box(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	c: any?,
	alpha: number?
): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x * P, y * P)
	f.Size = UDim2.fromOffset(w * P, h * P)
	if c then
		f.BackgroundColor3 = color(c)
		f.BackgroundTransparency = alpha or 0
	else
		f.BackgroundTransparency = 1
	end
	f.Active = false
	f.Interactable = false
	f.Parent = parent
	return f
end

local function round(f: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = f
end

local function gradient(
	parent: Instance,
	colors: ColorSequence?,
	alpha: NumberSequence?,
	rotation: number?
): UIGradient
	local g = Instance.new("UIGradient")
	if colors then
		g.Color = colors
	end
	if alpha then
		g.Transparency = alpha
	end
	g.Rotation = rotation or 0
	g.Parent = parent
	return g
end

-- Moving pieces write a property only when it visibly changes: positions and sizes in whole screen pixels,
-- transparency in 1/40 steps, rotation in whole degrees, colours and scales in fine steps. A slow drift or
-- fade then reaches the engine a few times a second instead of every frame, which keeps a shelf of moving
-- cards light inside the game's large ScreenGui, where each change costs far more than the maths behind it.
local function seenTable(): { [Instance]: any }
	return setmetatable({}, { __mode = "k" }) :: any
end
local seenPosition, seenSize, seenAlpha, seenStroke = seenTable(), seenTable(), seenTable(), seenTable()
local seenRotation, seenShown, seenColor, seenScale = seenTable(), seenTable(), seenTable(), seenTable()

local function setPosition(f: GuiObject, x: number, y: number)
	local px, py = math.round(x), math.round(y)
	local key = px * 8192 + py
	if seenPosition[f] ~= key then
		seenPosition[f] = key
		f.Position = UDim2.fromOffset(px, py)
	end
end

local function setSize(f: GuiObject, w: number, h: number)
	local pw, ph = math.max(0, math.round(w)), math.max(0, math.round(h))
	local key = pw * 8192 + ph
	if seenSize[f] ~= key then
		seenSize[f] = key
		f.Size = UDim2.fromOffset(pw, ph)
	end
end

local function setAlpha(f: GuiObject, a: number)
	local q = math.clamp(math.round(a * 40) / 40, 0, 1)
	if seenAlpha[f] ~= q then
		seenAlpha[f] = q
		f.BackgroundTransparency = q
	end
end

local function setStrokeAlpha(s: UIStroke, a: number)
	local q = math.clamp(math.round(a * 40) / 40, 0, 1)
	if seenStroke[s] ~= q then
		seenStroke[s] = q
		s.Transparency = q
	end
end

-- Rotation of a GuiObject or a UIGradient. Rounded with floor: math.round turns a small negative angle into a
-- negative zero, which the cache takes for zero and then never rewrites, so a card could rest on -0 not 0.
local function setRotation(f: Instance, degrees: number)
	local q = math.floor(degrees + 0.5)
	if seenRotation[f] ~= q then
		seenRotation[f] = q;
		(f :: any).Rotation = q
	end
end

local function setShown(f: GuiObject, on: boolean)
	if seenShown[f] ~= on then
		seenShown[f] = on
		f.Visible = on
	end
end

local function setColor(f: GuiObject, c: Color3)
	local key = math.round(c.R * 255) * 65536 + math.round(c.G * 255) * 256 + math.round(c.B * 255)
	if seenColor[f] ~= key then
		seenColor[f] = key
		f.BackgroundColor3 = c
	end
end

local function setScale(s: UIScale, v: number)
	local q = math.round(v * 200) / 200
	if seenScale[s] ~= q then
		seenScale[s] = q
		s.Scale = q
	end
end

-- Snaps to the art-pixel grid, so moving bits step like 16-bit sprites.
local function place(f: GuiObject, x: number, y: number)
	setPosition(f, math.round(x) * P, math.round(y) * P)
end

-- A filled pixel circle from merged scanlines (no overlaps, so it can be translucent).
local function pixelCircle(parent: Instance, cx: number, cy: number, r: number, c: any, alpha: number?): Frame
	local g = box(parent, cx, cy, 0, 0)
	local widths = {}
	for y = -r, r - 1 do
		table.insert(widths, math.max(1, math.round(math.sqrt(r * r - (y + 0.5) ^ 2))))
	end
	local start = 1
	for i = 2, #widths + 1 do
		if widths[i] ~= widths[start] then
			local w = widths[start]
			box(g, -w, -r + start - 1, 2 * w, i - start, c, alpha)
			start = i
		end
	end
	return g
end

-- Character-grid pixel art: each row's runs of one colour merge into one rectangle; "." is empty.
local function sprite(
	parent: Instance,
	x: number,
	y: number,
	rows: { string },
	palette: { [string]: any },
	alpha: number?
): Frame
	local g = box(parent, x, y, 0, 0)
	for r, line in rows do
		local start, run = 1, line:sub(1, 1)
		for i = 2, #line + 1 do
			local ch = line:sub(i, i)
			if ch ~= run then
				if palette[run] then
					box(g, start - 1, r - 1, i - start, 1, palette[run], alpha)
				end
				start, run = i, ch
			end
		end
	end
	return g
end

-- A straight line between two art points (centre-anchored, so it can rotate).
local function streak(
	parent: Instance,
	x1: number,
	y1: number,
	x2: number,
	y2: number,
	thick: number,
	c: any,
	alpha: number?
): Frame
	local dx, dy = x2 - x1, y2 - y1
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset((x1 + x2) / 2 * P, (y1 + y2) / 2 * P)
	f.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) * P, thick * P)
	f.Rotation = math.deg(math.atan2(dy, dx))
	f.BackgroundColor3 = color(c)
	f.BackgroundTransparency = alpha or 0
	f.Active = false
	f.Interactable = false
	f.Parent = parent
	return f
end

-- A plus-shaped star that swells from a dot to a cross and back; `alpha` (0 by default) keeps a faint one faint.
local function twinkle(
	parent: Instance,
	anims: { Anim },
	x: number,
	y: number,
	c: any,
	size: number,
	rate: number,
	phase: number,
	alpha: number?
): Frame
	local lo = alpha or 0
	local g = box(parent, x, y, 0, 0)
	local core = box(g, 0, 0, 1, 1, c)
	local arms = {}
	for _, a in { { -size, 0, size, 1 }, { 1, 0, size, 1 }, { 0, -size, 1, size }, { 0, 1, 1, size } } do
		table.insert(arms, box(g, a[1], a[2], a[3], a[4], c))
	end
	table.insert(anims, function(t)
		local v = wave(t, rate, phase)
		setAlpha(core, lo + (1 - lo) * 0.6 * (1 - v))
		local on = v > 0.4
		local armAlpha = lo + (1 - lo) * (0.2 + 0.6 * (1 - v))
		for _, arm in arms do
			setShown(arm, on)
			if on then
				setAlpha(arm, armAlpha)
			end
		end
	end)
	return g
end

local NOTE = { ".##", ".#.", ".#.", "##.", "##." }

-- Drawing kit for one layer: coordinates are art pixels from the layer's top-left. Moving parts add an
-- animation step to `anims`; `b.top` remembers the colour along the top of the layer's background. Each moving
-- piece is one child of the layer (a group when it takes several frames), so a card's pieces can be counted.
local function painter(layer: Frame, anims: { Anim }): any
	local b: any = {}
	local function anim(fn: Anim)
		table.insert(anims, fn)
	end
	b.anim = anim

	function b.rect(x: number, y: number, w: number, h: number, c: any, alpha: number?): Frame
		return box(layer, x, y, w, h, c, alpha)
	end
	function b.group(x: number, y: number): Frame
		return box(layer, x, y, 0, 0)
	end
	-- Stepped vertical bands, top to bottom: one frame and a hard-stop gradient.
	function b.sky(colors: { string }): Frame
		local f = box(layer, 0, 0, W, H, WHITE)
		local keys = {}
		local n = #colors
		for i, hex in colors do
			local col = Color3.fromHex(hex)
			table.insert(keys, ColorSequenceKeypoint.new(if i == 1 then 0 else (i - 1) / n + 0.001, col))
			table.insert(keys, ColorSequenceKeypoint.new(if i == n then 1 else i / n, col))
		end
		gradient(f, ColorSequence.new(keys), nil, 90)
		b.top = Color3.fromHex(colors[1])
		return f
	end
	-- A calm backdrop: one smooth two-tone vertical gradient, lighter at the top.
	function b.calm(top: any, bottom: any): Frame
		local f = box(layer, 0, 0, W, H, WHITE)
		f.Name = "Calm"
		gradient(f, ColorSequence.new(color(top), color(bottom)), nil, 90)
		b.top = color(top)
		return f
	end
	function b.circle(cx: number, cy: number, r: number, c: any, alpha: number?): Frame
		return pixelCircle(layer, cx, cy, r, c, alpha)
	end
	-- A soft round light (smooth edge).
	function b.glow(cx: number, cy: number, r: number, c: any, alpha: number?): Frame
		local f = box(layer, cx - r, cy - r, 2 * r, 2 * r, c, alpha)
		round(f, UDim.new(0.5, 0))
		return f
	end
	-- A rounded outline (orbit, lensing ring or water ripple); `thick` is in screen pixels.
	function b.ring(
		cx: number,
		cy: number,
		rx: number,
		ry: number,
		c: any,
		thick: number,
		alpha: number?
	): (Frame, UIStroke)
		local f = box(layer, cx - rx, cy - ry, 2 * rx, 2 * ry)
		round(f, UDim.new(0.5, 0))
		local s = Instance.new("UIStroke")
		s.Color = color(c)
		s.Thickness = thick
		s.Transparency = alpha or 0
		s.Parent = f
		return f, s
	end
	-- A straight line (constellations, light ribbons, impact dashes, a breeze).
	function b.line(
		x1: number,
		y1: number,
		x2: number,
		y2: number,
		thick: number,
		c: any,
		alpha: number?
	): Frame
		return streak(layer, x1, y1, x2, y2, thick, c, alpha)
	end
	function b.sprite(
		x: number,
		y: number,
		rows: { string },
		palette: { [string]: any },
		alpha: number?
	): Frame
		return sprite(layer, x, y, rows, palette, alpha)
	end
	function b.stars(points: { { number } }, c: any, alpha: number?)
		for _, p in points do
			box(layer, p[1], p[2], 1, 1, c, alpha)
		end
	end
	function b.twinkle(
		x: number,
		y: number,
		c: any,
		size: number,
		rate: number,
		phase: number,
		alpha: number?
	): Frame
		return twinkle(layer, anims, x, y, c, size, rate, phase, alpha)
	end
	-- Fades a frame in and out on a loop (glows, glints, bulbs).
	function b.blink(f: GuiObject, rate: number, phase: number, low: number?, high: number?)
		local lo, hi = low or 0, high or 1
		anim(function(t)
			setAlpha(f, lo + (hi - lo) * (1 - wave(t, rate, phase)))
		end)
	end
	-- A 16-bit cloud with a flat base whose top-left is (x, y); puffs rise one pixel above it.
	function b.cloud(x: number, y: number, w: number, c: any, shade: any?, alpha: number?): Frame
		local g = box(layer, x, y, 0, 0)
		box(g, math.floor(w * 0.15), 0, math.max(2, math.floor(w * 0.3)), 1, c, alpha)
		box(g, math.floor(w * 0.5), -1, math.max(2, math.floor(w * 0.28)), 2, c, alpha)
		box(g, 1, 1, w - 2, 1, c, alpha)
		box(g, 0, 2, w, 2, c, alpha)
		if shade then
			box(g, 1, 4, w - 2, 1, shade, alpha)
		end
		return g
	end
	-- Moves `obj` from (x, y) by (dx, dy) every `period` seconds, swaying `sway` pixels and fading `fades` in
	-- and out along the way.
	function b.mover(
		obj: GuiObject,
		fades: { Frame },
		x: number,
		y: number,
		dx: number,
		dy: number,
		period: number,
		phase: number,
		sway: number?
	)
		local bases = {}
		for i, f in fades do
			bases[i] = f.BackgroundTransparency
		end
		anim(function(t)
			local u = (t / period + phase) % 1
			local s = if sway then math.sin(t * 2.3 + phase * 6.283) * sway else 0
			place(obj, x + dx * u + s, y + dy * u)
			local fade = (1 - math.sin(u * math.pi)) ^ 3
			for i, f in fades do
				setAlpha(f, bases[i] + (1 - bases[i]) * fade)
			end
		end)
	end
	-- Moves a group drawn at (x, y) (a cloud, a sprite) like `b.mover`, fading all of its frames together.
	function b.drift(
		g: Frame,
		x: number,
		y: number,
		dx: number,
		dy: number,
		period: number,
		phase: number,
		sway: number?
	): Frame
		local fades = {}
		for _, f in g:GetChildren() do
			if f:IsA("Frame") then
				table.insert(fades, f)
			end
		end
		b.mover(g, fades, x, y, dx, dy, period, phase, sway)
		return g
	end
	function b.particle(
		x: number,
		y: number,
		w: number,
		h: number,
		c: any,
		alpha: number?,
		dx: number,
		dy: number,
		period: number,
		phase: number,
		sway: number?
	): Frame
		local f = box(layer, x, y, w, h, c, alpha)
		b.mover(f, { f }, x, y, dx, dy, period, phase, sway)
		return f
	end
	-- A bubble: a pale disc with a glint, rising and wobbling; a shimmering one's glint flickers. Options: period
	-- (4.6 s), rise (26 px), alpha (the body at its strongest, 0.55), color, shimmer.
	function b.bubble(x: number, y: number, phase: number, o: { [string]: any }?): Frame
		local opts = o or {}
		local period: number, rise: number, alpha: number =
			opts.period or 4.6, opts.rise or 26, opts.alpha or 0.55
		local g = box(layer, x, y, 0, 0)
		local body = box(g, 0, 0, 2, 2, opts.color or "#D6F6FF", alpha)
		round(body, UDim.new(0.5, 0))
		local glint = box(g, 0, 0, 1, 1, WHITE, alpha - 0.4)
		anim(function(t)
			local u = (t / period + phase) % 1
			place(g, x + math.sin(t * 2.3 + phase * 6.283), y - rise * u)
			local fade = (1 - math.sin(u * math.pi)) ^ 3
			setAlpha(body, alpha + (1 - alpha) * fade)
			local shine = alpha - 0.4 + (if opts.shimmer then 0.4 * (1 - wave(t, 7, phase * 9)) else 0)
			setAlpha(glint, shine + (1 - shine) * fade)
		end)
		return g
	end
	-- A soft pastel bubble: a translucent body with a rim and a glint, floating up, wobbling and fading in and
	-- out along the way.
	function b.softBubble(x: number, y: number, c: any, period: number, phase: number)
		local g = box(layer, x, y, 0, 0)
		local body = box(g, 0, 0, 3, 3, c, 0.7)
		round(body, UDim.new(0.5, 0))
		local rim = Instance.new("UIStroke")
		rim.Color = color(c)
		rim.Thickness = 1
		rim.Transparency = 1
		rim.Parent = body
		local glint = box(g, 0.5, 0.5, 0.5, 0.5, WHITE, 1)
		anim(function(t)
			local u = (t / period + phase) % 1
			place(g, x + math.sin(t * 1.6 + phase * 6.283) * 1.5, y - 34 * u)
			local fade = (1 - math.sin(u * math.pi)) ^ 2
			setAlpha(body, 0.7 + 0.3 * fade)
			setStrokeAlpha(rim, 0.3 + 0.7 * fade)
			setAlpha(glint, 0.15 + 0.85 * fade)
		end)
	end
	-- A soft vignette: darkens the layer's sides and floor, leaving its top colour as it is.
	function b.vignette(c: any, strength: number)
		local edge = 1 - strength
		gradient(
			box(layer, 0, 0, W, H, c),
			nil,
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, edge),
				NumberSequenceKeypoint.new(0.3, 1),
				NumberSequenceKeypoint.new(0.7, 1),
				NumberSequenceKeypoint.new(1, edge),
			}),
			0
		)
		gradient(
			box(layer, 0, 0, W, H, c),
			nil,
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 1),
				NumberSequenceKeypoint.new(1, edge),
			}),
			90
		)
	end
	-- A thin wind arc: the crest of a circle of radius r (its trough when `low`) with its apex at (x, y),
	-- drifting with the breeze and fading in and out every `period` seconds.
	function b.windArc(x: number, y: number, r: number, c: any, period: number, phase: number, low: boolean?)
		local cy = if low then y - r else y + r
		local arc, stroke = b.ring(x, cy, r, r, c, 1, 1)
		gradient(stroke, nil, ARC_FADE, if low then 270 else 90)
		anim(function(t)
			local u = (t / period + phase) % 1
			setPosition(arc, (x - r - 4 + 8 * u) * P, (cy - r) * P)
			setStrokeAlpha(stroke, 0.4 + 0.6 * (1 - math.sin(u * math.pi)) ^ 2)
		end)
	end
	-- A soft round light: faint discs stacked from radius r down, each a touch stronger than the one around it
	-- (about 1% at the rim, times `gain`), so the light fades in smoothly with no visible rings. It breathes
	-- gently at `rate`, or follows `level` (its strength at time t; it breathes between 0.6 and 1) when given.
	-- Colours run from `outer` at the rim to `inner` at the centre; the discs share one group, the "Aura".
	function b.softLight(
		cx: number,
		cy: number,
		r: number,
		steps: number,
		outer: any,
		inner: any,
		rate: number,
		gain: number?,
		level: ((t: number) -> number)?
	): Frame
		local group = box(layer, 0, 0, 0, 0)
		group.Name = "Aura"
		group:SetAttribute("Gain", gain or 1)
		local from, to = color(outer), color(inner)
		local discs, strengths = {}, {}
		for i = 1, steps do
			local u = (i - 1) / (steps - 1)
			local radius = r * (1 - 0.8 * u)
			local disc = box(group, cx - radius, cy - radius, 2 * radius, 2 * radius, from:Lerp(to, u), 1)
			round(disc, UDim.new(0.5, 0))
			discs[i], strengths[i] = disc, (0.012 + 0.06 * u) * (gain or 1)
		end
		-- The discs are faint, so their strength steps (1/24 of the level) rather than their transparency, and
		-- they are rewritten only when it steps: a few times a second while breathing.
		local drawn = -1
		anim(function(t)
			local k = math.round((if level then level(t) else 0.6 + 0.4 * wave(t, rate, 0)) * 24) / 24
			if k ~= drawn then
				drawn = k
				for i, disc in discs do
					disc.BackgroundTransparency = 1 - strengths[i] * k
				end
			end
		end)
		return group
	end
	-- The tier's breathing backlight behind the pet (from Kite up): its soft light in the tier's tint, or in
	-- `colors`. Options: colors, steps (7), rate (1.1), gain (1), level.
	function b.backlight(cx: number, cy: number, r: number, o: { [string]: any }?): Frame
		local opts = o or {}
		local pair = opts.colors or AURAS[b.tier] or AURAS.KITE
		return b.softLight(
			cx,
			cy,
			r,
			opts.steps or 7,
			pair[1],
			pair[2],
			opts.rate or 1.1,
			opts.gain or 1,
			opts.level
		)
	end
	-- A streak of light gliding from (x0, y0) to (x1, y1) every `period` seconds, lying along its path and fading
	-- in and out: a breeze, a wind or jet-stream streak, rising warm air, a starlight current, a shooting star.
	-- Options: len, period, phase, alpha (its strongest transparency), wobble (px, across its path), thick, duty
	-- (the share of each period it is out, hidden the rest) and tail (bright at its head and fading back, instead
	-- of soft at both ends).
	function b.glide(x0: number, y0: number, x1: number, y1: number, c: any, o: { [string]: any }): Frame
		local len: number, period: number, phase: number = o.len or 10, o.period or 5, o.phase or 0
		local alpha: number, wobble: number, duty: number = o.alpha or 0.3, o.wobble or 0, o.duty or 1
		local dx, dy = x1 - x0, y1 - y0
		local d = math.max(0.001, math.sqrt(dx * dx + dy * dy))
		local ux, uy = dx / d, dy / d
		local line = streak(layer, 0, 0, ux * len, uy * len, o.thick or 0.5, c, 1)
		gradient(line, nil, if o.tail then TAIL_FADE else FADE_ENDS, 0)
		local back = if o.tail then len / 2 else 0
		local power = if o.tail then 3 else 2
		anim(function(t)
			local k = ((t / period + phase) % 1) / duty
			setShown(line, k < 1)
			if k < 1 then
				local w = math.sin(k * 2 * math.pi) * wobble
				local hx, hy = x0 + dx * k - uy * w, y0 + dy * k + ux * w
				setPosition(line, (hx - ux * back) * P, (hy - uy * back) * P)
				setAlpha(line, alpha + (1 - alpha) * (1 - math.sin(k * math.pi)) ^ power)
			end
		end)
		return line
	end
	-- A ring spreading out from (cx, cy) every `period` seconds, from radii `from` to `to` (art px), sinking
	-- `drop` px as it goes and fading as it grows: water ripples, signal pulses, tractor-beam rings. Options:
	-- from, to, period, phase, strength (its strongest opacity, 0.6), drop, thick (screen px).
	function b.ripple(cx: number, cy: number, c: any, o: { [string]: any }): Frame
		local from: { number }, to: { number } = o.from, o.to
		local period: number, phase: number = o.period, o.phase or 0
		local strength: number, drop: number = o.strength or 0.6, o.drop or 0
		local ring, stroke = b.ring(cx, cy, from[1], from[2], c, o.thick or 1, 1)
		anim(function(t)
			local u = (t / period + phase) % 1
			local rx, ry = from[1] + (to[1] - from[1]) * u, from[2] + (to[2] - from[2]) * u
			setPosition(ring, (cx - rx) * P, (cy + drop * u - ry) * P)
			setSize(ring, 2 * rx * P, 2 * ry * P)
			setStrokeAlpha(stroke, 1 - strength * math.sin(math.min(1, u * 4) * math.pi / 2) * (1 - u))
		end)
		return ring
	end
	-- A thin halo ring around (cx, cy) that breathes at `rate`: growing `grow` px and brightening from
	-- transparency `low` to `high`. Options: thick (screen px, 1), rate, low, high, grow.
	function b.halo(cx: number, cy: number, rx: number, ry: number, c: any, o: { [string]: any }): Frame
		local low: number, high: number = o.low or 0.62, o.high or 0.34
		local grow: number, rate: number = o.grow or 0.75, o.rate or 1.25
		local ring, stroke = b.ring(cx, cy, rx, ry, c, o.thick or 1, low)
		anim(function(t)
			local v = wave(t, rate, 0)
			local g = grow * v
			setPosition(ring, (cx - rx - g) * P, (cy - ry - g) * P)
			setSize(ring, 2 * (rx + g) * P, 2 * (ry + g) * P)
			setStrokeAlpha(stroke, low - (low - high) * v)
		end)
		return ring
	end
	-- A small flake (a leaf, feather, plume, acorn or soul-wisp): a rounded w x h chip, with an optional lighter
	-- `tip` over its front third, drifting from (x, y) by (dx, dy) every `period` seconds. It sways `sway` px and
	-- tilts `rock` degrees about `angle` with the same swing, the way a falling leaf tilts as it glides, and
	-- fades in and out along the way. Options: w, h, alpha, dx, dy, period, phase, sway, rock, angle, tip.
	function b.flake(x: number, y: number, c: any, o: { [string]: any }): Frame
		local w: number, h: number, alpha: number = o.w or 2, o.h or 1, o.alpha or 0.3
		local dx: number, dy: number = o.dx or 0, o.dy or 0
		local period: number, phase: number = o.period or 8, o.phase or 0
		local sway: number, rock: number, angle: number = o.sway or 1, o.rock or 0, o.angle or 0
		local f = streak(layer, x - w / 2, y, x + w / 2, y, h, c, 1)
		round(f, UDim.new(0.5, 0))
		local tip = if o.tip then box(f, w * 2 / 3, 0, w / 3, h, o.tip, 1) else nil
		if tip then
			round(tip, UDim.new(0.5, 0))
		end
		anim(function(t)
			local u = (t / period + phase) % 1
			local s = math.sin(t * 1.9 + phase * 2 * math.pi)
			setPosition(f, (x + dx * u + s * sway) * P, (y + dy * u) * P)
			setRotation(f, angle + s * rock)
			local shown = alpha + (1 - alpha) * (1 - math.sin(u * math.pi)) ^ 3
			setAlpha(f, shown)
			if tip then
				setAlpha(tip, shown)
			end
		end)
		return f
	end
	-- A puff of steam or cloud: a soft round wisp rising `rise` px from (x, y) every `period` seconds, swelling to
	-- `grow` px across as it thins out. Options: period, phase, rise, grow, alpha.
	function b.puff(x: number, y: number, c: any, o: { [string]: any }): Frame
		local period: number, phase: number, rise: number = o.period or 4, o.phase or 0, o.rise or 10
		local grow: number, alpha: number = o.grow or 2, o.alpha or 0.5
		local f = box(layer, x, y, 1, 1, c, 1)
		round(f, UDim.new(0.5, 0))
		anim(function(t)
			local u = (t / period + phase) % 1
			local r = 0.75 + grow * u
			local cx = x + math.sin(t * 1.3 + phase * 2 * math.pi) * 0.8
			setPosition(f, (cx - r) * P, (y - rise * u - r) * P)
			setSize(f, 2 * r * P, 2 * r * P)
			setAlpha(f, alpha + (1 - alpha) * math.max(1 - u / 0.12, u ^ 1.6))
		end)
		return f
	end
	-- A crackling electric spark: a small zigzag that flashes for the first sixth of every `period` seconds,
	-- flickering between two mirrored shapes.
	function b.spark(x: number, y: number, c: any, period: number, phase: number): Frame
		local g = box(layer, x, y, 0, 0)
		for _, s in { { -1, -2, 1, 0 }, { 1, 0, -1, 1 }, { -1, 1, 1, 3 } } do
			streak(g, s[1], s[2], s[3], s[4], 1, c, 0)
		end
		anim(function(t)
			local on = (t / period + phase) % 1 < 0.16
			setShown(g, on)
			if on then
				setRotation(g, if math.floor(t / 0.06) % 2 == 0 then 0 else 180)
			end
		end)
		return g
	end
	-- A slow prism sheen: a soft diagonal band of gold, rose and sky light that sweeps across, then rests out
	-- of sight for the rest of each `period`.
	function b.sheen(period: number, alpha: number)
		local band = box(layer, -30, -8, 12, H + 16, WHITE, alpha)
		band.Rotation = 18
		gradient(band, SHEEN_COLORS, SHEEN_FADE, 0)
		anim(function(t)
			local u = (t / period) % 1
			setPosition(band, (-30 + 92 * math.min(1, u / 0.55)) * P, -8 * P)
		end)
	end
	function b.spin(obj: GuiObject, rate: number): GuiObject
		anim(function(t)
			setRotation(obj, (t * rate) % 360)
		end)
		return obj
	end
	-- A sunburst: n lines through (cx, cy), brightest at the centre, turning `rate` degrees a second.
	function b.rays(
		cx: number,
		cy: number,
		n: number,
		len: number,
		thick: number,
		c: any,
		alpha: number,
		rate: number?
	)
		local g = box(layer, cx, cy, 0, 0)
		for i = 0, n - 1 do
			local f = streak(g, -len, 0, len, 0, thick, c, alpha)
			f.Rotation = i * 180 / n
			gradient(f, nil, FADE_ENDS, 0)
		end
		if rate then
			b.spin(g, rate)
		end
		return g
	end
	-- A musical note that floats up and fades.
	function b.note(x: number, y: number, c: any, phase: number)
		local g = sprite(layer, x, y, NOTE, { ["#"] = c })
		local fades = {}
		for _, f in g:GetChildren() do
			table.insert(fades, f :: Frame)
		end
		b.mover(g, fades, x, y, 3, -16, 4.8, phase, 1)
	end
	-- Particles that circle a point on a tilted orbit; ones behind the pet hide. Each particle (with its tail) is
	-- one group.
	function b.orbit(
		cx: number,
		cy: number,
		rx: number,
		ry: number,
		colors: { string },
		speed: number,
		trail: boolean?
	)
		local n = #colors
		for k, c in colors do
			local g = box(layer, 0, 0, 0, 0)
			local head = box(g, 0, 0, 1, 1, c)
			local tail = if trail then box(g, 0, 0, 1, 1, c, 0.55) else nil
			anim(function(t)
				local a = t * speed + (k - 1) * 2 * math.pi / n
				local front = math.sin(a) > -0.3
				setShown(head, front)
				place(head, cx + rx * math.cos(a), cy + ry * math.sin(a))
				if tail then
					local back = a - 0.25 * math.sign(speed)
					setShown(tail, front)
					place(tail, cx + rx * math.cos(back), cy + ry * math.sin(back))
				end
			end)
		end
	end
	-- A comic impact sparkle that pops in and out.
	function b.pop(x: number, y: number, c: any, period: number, phase: number)
		local g = box(layer, x, y, 0, 0)
		local core = box(g, 0, 0, 1, 1, WHITE)
		local small = { box(g, -1, 0, 3, 1, c), box(g, 0, -1, 1, 3, c) }
		local big = { box(g, -2, 0, 5, 1, c), box(g, 0, -2, 1, 5, c) }
		anim(function(t)
			local u = (t / period + phase) % 1
			setShown(core, u < 0.3)
			for _, f in small do
				setShown(f, u < 0.3)
			end
			for _, f in big do
				setShown(f, u > 0.08 and u < 0.2)
			end
		end)
		core.ZIndex, small[1].ZIndex, small[2].ZIndex = 2, 1, 1
	end
	return b
end

--------------------------------------------------------------------------------------------------------------
-- Backdrops. Art pixels: 46 wide, 36 tall; the portrait covers the middle. The five wanted pets keep rich
-- scenes so they stand out as the goals; every other pet sits on its tier's two-tone gradient.
--------------------------------------------------------------------------------------------------------------
local BACKDROPS: { [string]: (b: any) -> () } = {}

-- Roaring fire under a turning sunburst, a heat aura behind the wings and rising embers, in Sky High gold.
BACKDROPS.Phoenix = function(b)
	b.sky({ "#2C1204", "#4A2006", "#6C3208", "#8E460A", "#B05C0C", "#CC740F" })
	b.rays(23, 19, 6, 32, 3, "#FFB547", 0.62, 8)
	b.glow(23, 19, 17, "#FF9A1A", 0.62)
	b.glow(23, 19, 12, "#FFC547", 0.58)
	b.glow(23, 19, 7, "#FFE89A", 0.62)
	for i = 0, 7 do
		local x = i * 6 - 1
		local outer = b.rect(x, H - 3, 5, 3, "#FF5400")
		local inner = b.rect(x + 1, H - 2, 3, 2, "#FFD426")
		local core = b.rect(x + 2, H - 1, 1, 1, "#FFF6D0")
		b.anim(function(t)
			local h = 3 + math.round(3 * wave(t, 6 + i % 3, i * 1.7))
			setPosition(outer, x * P, (H - h) * P)
			setSize(outer, 5 * P, h * P)
			setPosition(inner, (x + 1) * P, (H - h + 2) * P)
			setSize(inner, 3 * P, (h - 2) * P)
			setPosition(core, (x + 2) * P, (H - h + 3) * P)
			setSize(core, P, math.max(1, h - 3) * P)
		end)
	end
	for i, x in { 4, 11, 19, 28, 36, 42 } do
		b.particle(x, 32, 1, 1, if i % 2 == 0 then "#FFD426" else "#FF8A3D", 0, 3, -30, 2.6, i * 0.17, 1.5)
	end
end

-- Deep space in Over The Moon magenta: violet nebulae, lensing rings and a swirling accretion disk.
BACKDROPS.VoidCore = function(b)
	b.sky({ "#0B0312", "#14051F", "#1E072D", "#280A39", "#1E072D", "#14051F" })
	b.glow(8, 7, 11, "#7E22CE", 0.7)
	b.glow(40, 30, 12, "#BE185D", 0.72)
	b.glow(39, 5, 7, "#C026D3", 0.78)
	b.glow(23, 18, 14, "#A855F7", 0.5)
	b.glow(23, 18, 8, "#F0ABFC", 0.5)
	b.stars(
		{ { 3, 3 }, { 15, 2 }, { 30, 4 }, { 44, 12 }, { 2, 30 }, { 18, 33 }, { 36, 34 }, { 44, 26 } },
		WHITE,
		0.3
	)
	b.twinkle(12, 9, WHITE, 1, 2.4, 0)
	b.twinkle(35, 28, "#F5D0FE", 1, 1.9, 1.8)
	b.ring(23, 18, 21, 21, "#D8B4FE", 1, 0.7)
	b.ring(23, 18, 16, 16, "#F5D0FE", 1, 0.78)
	local _, disk = b.ring(23, 19, 23, 6, WHITE, 3, 0.2)
	local swirl = gradient(
		disk,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#F59E0B")),
			ColorSequenceKeypoint.new(0.3, Color3.fromHex("#FDE68A")),
			ColorSequenceKeypoint.new(0.6, Color3.fromHex("#8B5CF6")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#F59E0B")),
		}),
		nil,
		0
	)
	b.anim(function(t)
		setRotation(swirl, (t * 50) % 360)
	end)
end

-- A violet midnight sky of twinkling constellations, warming to magenta at the horizon, over moonlit clouds.
BACKDROPS.MoonFisher = function(b)
	b.sky({ "#150B30", "#1F0F44", "#2C1456", "#3B1964", "#4E1F70" })
	for s, shape in { { { 3, 4 }, { 8, 2 }, { 13, 5 }, { 11, 10 } }, { { 33, 3 }, { 38, 6 }, { 43, 3 } } } do
		for i = 2, #shape do
			local a, z = shape[i - 1], shape[i]
			b.line(a[1] + 0.5, a[2] + 0.5, z[1] + 0.5, z[2] + 0.5, 0.5, "#DCCDFF", 0.72)
		end
		for k, p in shape do
			b.blink(b.rect(p[1], p[2], 1, 1, "#F0E8FF"), 1.4 + 0.35 * k, s * 2.3 + k * 1.7, 0, 0.75)
		end
	end
	b.stars({ { 20, 3 }, { 27, 8 }, { 41, 12 }, { 3, 15 }, { 24, 1 } }, WHITE, 0.4)
	b.twinkle(18, 11, WHITE, 1, 2.2, 0.5)
	b.twinkle(44, 9, "#FFF6C2", 1, 1.8, 2)
	b.cloud(-3, 29, 16, "#6E5AA8", "#47387F")
	b.cloud(30, 30, 18, "#6E5AA8", "#47387F")
	b.rect(0, 33, W, 3, "#47387F")
	b.rect(1, 29, 10, 1, "#A592D4")
	b.rect(32, 30, 11, 1, "#A592D4")
end

-- A celestial nebula: rainbow galaxy dust, swirling light ribbons and golden constellation sparkles.
BACKDROPS.NoillirkPrime = function(b)
	b.sky({ "#0C0722", "#140B33", "#1C0F44", "#24124F", "#1C0F44", "#140B33" })
	b.glow(7, 27, 13, "#C026D3", 0.66)
	b.glow(39, 9, 13, "#0EA5E9", 0.68)
	b.glow(33, 31, 10, "#F59E0B", 0.74)
	b.glow(23, 17, 13, "#A78BFA", 0.7)
	local dust = b.line(-6, 33, 52, 3, 7, WHITE, 0.55)
	local shine = gradient(
		dust,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#F472B6")),
			ColorSequenceKeypoint.new(0.25, Color3.fromHex("#FACC15")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("#4ADE80")),
			ColorSequenceKeypoint.new(0.75, Color3.fromHex("#38BDF8")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#A78BFA")),
		}),
		FADE_ENDS,
		0
	)
	for i, r in { { 0, 12, 46, 20, "#FDE68A" }, { 0, 24, 46, 8, "#F5D0FE" } } do
		local ribbon = b.line(r[1], r[2], r[3], r[4], 0.5, r[5], 0.3)
		gradient(ribbon, nil, FADE_ENDS, 0)
		b.anim(function(t)
			setRotation(
				ribbon,
				math.deg(math.atan2(r[4] - r[2], r[3] - r[1])) + math.sin(t * 0.9 + i * 2) * 6
			)
		end)
	end
	local offset = nil
	b.anim(function(t)
		local x = math.round(math.sin(t * 0.8) * 0.25 * 200) / 200
		if x ~= offset then
			offset = x
			shine.Offset = Vector2.new(x, 0)
		end
	end)
	b.stars({ { 4, 4 }, { 16, 2 }, { 28, 6 }, { 44, 3 }, { 2, 18 }, { 44, 20 }, { 14, 34 } }, WHITE, 0.3)
	b.twinkle(10, 8, "#FACC15", 1, 2.3, 0)
	b.twinkle(36, 4, "#FDE68A", 1, 1.9, 1.5)
	b.twinkle(41, 24, "#FACC15", 1, 2.6, 2.6)
	b.twinkle(5, 30, "#FDE68A", 1, 2.1, 3.7)
	-- Prism sparkles: rose and sky among the gold.
	b.twinkle(3, 13, "#F9A8D4", 1, 2.2, 0.9)
	b.twinkle(43, 15, "#A5E8FF", 1, 2.5, 2.2)
end

-- Warm wood grain under a comic sunburst: impact lines, flying notes and sparks.
BACKDROPS.TungTungSahur = function(b)
	b.sky({ "#94551F", "#A2602A", "#B06C32", "#A2602A", "#94551F" })
	for _, g in
		{
			{ 0, 3, 13 },
			{ 13, 4, 12 },
			{ 28, 2, 18 },
			{ 0, 9, 9 },
			{ 36, 10, 10 },
			{ 0, 27, 12 },
			{ 34, 26, 12 },
			{ 4, 33, 16 },
			{ 26, 34, 20 },
		}
	do
		b.rect(g[1], g[2], g[3], 1, "#874C1B")
	end
	b.circle(5, 16, 2, "#7A4318")
	b.circle(42, 19, 2, "#7A4318")
	b.rays(23, 18, 8, 34, 3, "#FFD9A0", 0.55, 10)
	b.glow(23, 18, 13, "#FFE8C0", 0.45)
	b.glow(23, 18, 7, "#FFF6E0", 0.4)
	for i, s in { { 2, 4, 6, 7 }, { 44, 4, 40, 7 }, { 1, 31, 5, 29 }, { 45, 31, 41, 29 } } do
		local dash = b.line(s[1], s[2], s[3], s[4], 1, WHITE, 0.2)
		b.anim(function(t)
			setShown(dash, (t / 0.9 + i * 0.25) % 1 < 0.45)
		end)
	end
	b.note(3, 24, "#FFF3D6", 0)
	b.note(40, 22, "#FFF3D6", 0.5)
	b.note(36, 8, "#FFE675", 0.25)
	b.particle(9, 30, 1, 1, "#FFE675", 0, 2, -14, 1.8, 0.1, 1)
	b.particle(36, 31, 1, 1, "#FFFFFF", 0, -2, -14, 2.1, 0.6, 1)
end

-- Tier backdrops: every other pet sits on its climb tier's two-tone gradient (top, bottom), so the shelf's
-- colour follows value from left to right: calm and muted through the lower tiers, richer from Sky High up.
local TIER_BACKDROPS: { [string]: { string } } = {
	GROUNDED = { "#4D6385", "#222C40" }, -- steel blue
	TREETOP = { "#3F6D80", "#1B3340" }, -- cyan slate
	KITE = { "#3B735E", "#183A30" }, -- emerald slate
	["CLOUD NINE"] = { "#6E5636", "#2B2116" }, -- amber bronze
	["JET STREAM"] = { "#8A4F4C", "#3E1D24" }, -- coral crimson
	["SKY HIGH"] = { "#9C7428", "#47300E" }, -- rich gold amber
	["OVER THE MOON"] = { "#74306E", "#2A1248" }, -- cosmic magenta violet
	["TRUE NOILLIRK"] = { "#352E76", "#110E2E" }, -- cosmic violet indigo, with a prism sheen
}
-- Robux pets: carved wood-gold.
local WOOD_BACKDROP = { "#8C6236", "#4A2F16" }

-- Every other pet's own ambient loop, sized to its tier: two or three faint, slow touches on Grounded and
-- Treetop; three to five crisp pieces over the tier's breathing backlight on Kite and Cloud Nine; five to eight
-- layered sparks, streaks and motes over a stronger aura from Jet Stream up. Pieces keep to the bands above,
-- below and beside the pet where they can, and pass behind it where they can't.
local LOOPS: { [string]: (b: any) -> () } = {}

-- Grounded ------------------------------------------------------------------------------------------------------

-- Two tiny leaves tumbling down past the Capybara (its tangerine warms and glints up top).
LOOPS.Capybara = function(b)
	b.flake(5, -2, "#8CC795", {
		w = 2.5,
		h = 1.2,
		alpha = 0.35,
		dx = 6,
		dy = 40,
		period = 9.5,
		sway = 1.5,
		rock = 40,
		angle = 20,
		tip = "#B9E0BE",
	})
	b.flake(40, -2, "#7DB887", {
		w = 2.5,
		h = 1.2,
		alpha = 0.4,
		dx = -5,
		dy = 40,
		period = 11,
		phase = 0.5,
		sway = 1.5,
		rock = 40,
		angle = -25,
		tip = "#A9D8B0",
	})
end

-- Tiny water bubbles rising slowly around the krill.
LOOPS.Krill = function(b)
	for _, s in { { 7, 37, 0, 7.5 }, { 38, 36, 0.4, 8.5 }, { 33, 39, 0.75, 7 } } do
		b.bubble(s[1], s[2], s[3], { period = s[4], rise = 38, alpha = 0.65 })
	end
end

-- Soft ripple rings spreading across the pond under the frog.
LOOPS.SkyFrog = function(b)
	for _, r in { { 12, 32, 0 }, { 12, 32, 0.5 }, { 34, 33, 0.27 } } do
		b.ripple(r[1], r[2], "#A9C3E6", {
			from = { 1.5, 0.5 },
			to = { 9, 2.4 },
			period = 5.6,
			phase = r[3],
			strength = 0.45,
		})
	end
end

-- Dew drops catching the light around the snail.
LOOPS.Snail = function(b)
	for _, d in { { 5, 9, 0 }, { 41, 5, 2.2 }, { 40, 31, 4.1 } } do
		b.twinkle(d[1], d[2], "#CFE6F7", 1, 1.15, d[3], 0.35)
	end
end

-- Soft golden pollen motes drifting slowly up.
LOOPS.Ladybug = function(b)
	for _, m in { { 8, 34, "#FFF6DA", 0 }, { 37, 32, "#F3D98B", 0.36 }, { 22, 36, "#FFEFC2", 0.68 } } do
		b.particle(m[1], m[2], 1, 1, m[3], 0.1, 3, -30, 7, m[4], 1.2)
	end
end

-- Autumn leaves and an acorn falling past the squirrel.
LOOPS.Squirrel = function(b)
	b.flake(4, -2, "#D9822B", {
		w = 2.5,
		h = 1.2,
		alpha = 0.35,
		dx = 5,
		dy = 40,
		period = 9,
		sway = 1.5,
		rock = 45,
		angle = 15,
		tip = "#F0B25A",
	})
	b.flake(41, -2, "#B5532A", {
		w = 2.5,
		h = 1.2,
		alpha = 0.35,
		dx = -4,
		dy = 40,
		period = 10.5,
		phase = 0.55,
		sway = 1.5,
		rock = 45,
		angle = -20,
		tip = "#D9822B",
	})
	b.flake(37, -2, "#A06A3A", {
		w = 1.8,
		h = 1.3,
		alpha = 0.35,
		dx = 1,
		dy = 40,
		period = 8,
		phase = 0.3,
		sway = 0.6,
		rock = 12,
		angle = -90,
		tip = "#5E3B1E",
	})
end

-- Treetop -------------------------------------------------------------------------------------------------------

-- A warm sunlit backlight breathing behind the bee (pale gold, so it reads as light on the cyan sky), and two
-- honey sparkles floating by.
LOOPS.Bumblebee = function(b)
	b.softLight(23, 18, 13, 7, "#FFE3A0", "#FFF6D6", 1.3)
	for _, s in { { 7, 10, 0 }, { 39, 25, 2.1 } } do
		local x, y, phase = s[1], s[2], s[3]
		local spark = b.twinkle(x, y, "#FFD979", 1, 2, phase)
		b.anim(function(t)
			place(spark, x + math.sin(t * 0.7 + phase) * 1.2, y + math.sin(t * 1.1 + phase) * 2)
		end)
	end
end

-- A few slow raindrops falling past.
LOOPS.Balloon = function(b)
	for _, d in { { 6, -3, 0 }, { 39, -3, 0.38 }, { 25, -3, 0.72 } } do
		b.particle(d[1], d[2], 1, 2, "#B9C7E2", 0.3, -2, 42, 4.2, d[3])
	end
end

-- A warm breeze shimmering across, and two specks of wing dust drifting with it.
LOOPS.Monarch = function(b)
	b.glide(-8, 8, 54, 8, "#FFE6CC", { len = 14, period = 6.5, alpha = 0.5, wobble = 1.5 })
	b.particle(10, 27, 1, 1, "#F6B26B", 0.15, 12, -9, 5.4, 0, 1)
	b.particle(31, 13, 1, 1, "#FFD9A0", 0.2, 9, -7, 6.2, 0.5, 1)
end

-- A slow water ripple spreading out behind the turtle, two rings apart.
LOOPS.MossTurtle = function(b)
	for i = 0, 1 do
		b.ripple(23, 27, "#9AD3CF", { from = { 5, 1.5 }, to = { 22, 6 }, period = 4.4, phase = i * 0.5 })
	end
end

-- Kite ----------------------------------------------------------------------------------------------------------

-- Warm air rising beside the balloon and small cloud wisps drifting by.
LOOPS.HotAirBalloon = function(b)
	b.backlight(23, 15, 13)
	for _, s in { { 8, 0, 5.5 }, { 38, 0.5, 6.2 } } do
		b.glide(
			s[1],
			38,
			s[1],
			0,
			"#FFE7B8",
			{ len = 6, period = s[3], phase = s[2], alpha = 0.3, wobble = 1.2 }
		)
	end
	b.drift(b.cloud(-8, 3, 7, "#E9F6EF", nil, 0.35), -8, 3, 62, 0, 12, 0)
	b.drift(b.cloud(-8, 31, 8, "#E9F6EF", nil, 0.4), -8, 31, 62, 0, 14, 0.55)
end

-- Water glints flashing below the dragonfly and quick breezes darting past above it.
LOOPS.Dragonfly = function(b)
	b.backlight(23, 19, 13)
	b.twinkle(9, 32, "#C8F6FF", 1, 2.6, 0, 0.1)
	b.twinkle(36, 31, "#C8F6FF", 1, 2.2, 1.9, 0.1)
	b.glide(-6, 5, 52, 3, "#E3FFF4", { len = 7, period = 3.2, alpha = 0.2, duty = 0.35, tail = true })
	b.glide(
		52,
		9,
		-6,
		8,
		"#E3FFF4",
		{ len = 6, period = 3.8, phase = 0.5, alpha = 0.25, duty = 0.3, tail = true }
	)
end

-- Twilight stars twinkling around the owl and one drifting by, under a soft moonlight that breathes.
LOOPS.Owl = function(b)
	b.backlight(23, 17, 14, { colors = { "#7FD0AE", "#EFFFF7" }, rate = 0.9 })
	b.twinkle(5, 3, "#FFF6D6", 1, 2.1, 0)
	b.twinkle(41, 4, "#E8FFF6", 1, 1.7, 2.3)
	b.twinkle(40, 31, "#FFF6D6", 1, 1.9, 4.2)
	b.particle(30, 2, 1, 1, "#F2FFF9", 0.2, -12, 3, 7.5, 0.3)
end

-- Fluffy cloud puffs drifting by and tiny star sparkles around the alpaca.
LOOPS.NimbusAlpaca = function(b)
	b.backlight(22, 18, 13)
	b.drift(b.cloud(-8, 3, 7, "#F1FBF6", nil, 0.3), -8, 3, 62, 0, 13, 0)
	b.drift(b.cloud(-8, 31, 8, "#F1FBF6", nil, 0.35), -8, 31, 62, 0, 15, 0.55)
	b.twinkle(5, 14, "#FFF3B0", 1, 2.3, 0.7)
	b.twinkle(40, 21, "#FFF3B0", 1, 2, 2.8)
end

-- Cloud Nine ----------------------------------------------------------------------------------------------------

-- Golden wind streaks sweeping past the eagle and a sun glint pulsing in the corner.
LOOPS.GoldenEagle = function(b)
	b.backlight(23, 18, 14)
	b.twinkle(6, 5, "#FFF1C2", 2, 1.6, 0)
	for _, s in { { 4, 0, 4.2 }, { 31, 0.35, 3.6 }, { 34, 0.7, 4.8 } } do
		b.glide(-10, s[1], 56, s[1] - 2, "#FFD98A", {
			len = 12,
			period = s[3],
			phase = s[2],
			alpha = 0.25,
			wobble = 0.8,
		})
	end
end

-- Feather plumes drifting down past the stork and soft cloud breezes shimmering across.
LOOPS.Stork = function(b)
	b.backlight(22, 17, 14)
	b.flake(41, -2, "#F6F2EA", {
		w = 3,
		h = 1.4,
		alpha = 0.15,
		dx = -10,
		dy = 40,
		period = 9,
		sway = 1.6,
		rock = 50,
		angle = 30,
		tip = "#FFFFFF",
	})
	b.flake(3, 30, "#F6F2EA", {
		w = 3,
		h = 1.4,
		alpha = 0.15,
		dx = 18,
		dy = 6,
		period = 8,
		phase = 0.5,
		sway = 1.2,
		rock = 45,
		angle = -20,
		tip = "#FFFFFF",
	})
	b.glide(-8, 4, 54, 3, "#FFF4DD", { len = 14, period = 6.5, phase = 0.2, alpha = 0.45, wobble = 1.2 })
	b.glide(-8, 32, 54, 33, "#FFF4DD", { len = 12, period = 7.5, phase = 0.7, alpha = 0.45, wobble = 1 })
end

-- Steam puffing up from the airship and a warm brass halo breathing around it.
LOOPS.Airship = function(b)
	b.backlight(22, 15, 14, { colors = { "#E0A64E", "#FFE7B3" } })
	b.halo(22, 16, 14, 14, "#E8BD6A", { rate = 1.3, low = 0.7, high = 0.35 })
	for _, p in { { 11, 9, 3.6, 0, 2.2 }, { 15, 8, 4.1, 0.4, 2.4 }, { 33, 9, 3.9, 0.75, 2 } } do
		b.puff(p[1], p[2], "#F4E9D6", { period = p[3], phase = p[4], rise = 10, grow = p[5], alpha = 0.45 })
	end
end

-- Soft pastel bubbles floating up through a gentle bioluminescent glow.
LOOPS.JellyPuff = function(b)
	b.backlight(23, 17, 13, { colors = { "#E7A0C4", "#FFE6F2" }, rate = 0.9 })
	for _, s in
		{
			{ 7, 36, "#FFC9E3", 0 },
			{ 38, 34, "#D8CCFF", 0.36 },
			{ 21, 38, "#C8F1EA", 0.7 },
			{ 30, 37, "#FFE3B8", 0.18 },
		}
	do
		b.softBubble(s[1], s[2], s[3], 7, s[4])
	end
end

-- Shimmering water bubbles rising past the axolotl through a soft peach glow.
LOOPS.Axolotl = function(b)
	b.backlight(22, 17, 14, { colors = { "#F2A48A", "#FFE5DA" } })
	for _, s in { { 3, 36, 0, 5.2 }, { 41, 34, 0.3, 5.8 }, { 5, 38, 0.6, 6.3 }, { 39, 37, 0.85, 5.5 } } do
		b.bubble(s[1], s[2], s[3], { period = s[4], rise = 34, alpha = 0.45, shimmer = true })
	end
end

-- Cloud puffs floating by and cheerful star sparkles around the shiba.
LOOPS.CloudShiba = function(b)
	b.backlight(22, 18, 13)
	b.drift(b.cloud(-9, 3, 8, "#FFF4E2", nil, 0.4), -9, 3, 62, 0, 14, 0.1)
	b.drift(b.cloud(-9, 31, 7, "#FFF4E2", nil, 0.45), -9, 31, 62, 0, 12, 0.6)
	b.twinkle(5, 12, "#FFE58A", 1, 2.4, 0)
	b.twinkle(40, 22, "#FFE58A", 1, 2.1, 1.7)
end

-- Prismatic light flecks floating around the owl inside a pulsing mystic halo.
LOOPS.PrismOwl = function(b)
	b.backlight(22, 17, 14)
	b.halo(22, 17, 14, 14, "#D9BBFF", { rate = 1.4, low = 0.7, high = 0.3 })
	for _, f in
		{
			{ 6, 6, "#F9A8D4", 0 },
			{ 38, 4, "#A5E8FF", 0.25 },
			{ 9, 31, "#FFE27A", 0.5 },
			{ 36, 33, "#C4B5FD", 0.75 },
		}
	do
		b.particle(f[1], f[2], 1, 1, f[3], 0, 1, -5, 3.4, f[4], 1)
	end
end

-- Jet Stream ----------------------------------------------------------------------------------------------------

-- Signal pulses spreading from the dish, signal lights orbiting and star streaks passing in the dark.
LOOPS.Satellite = function(b)
	b.backlight(23, 17, 15, { gain = 1.4, rate = 1.3 })
	for i = 0, 1 do
		b.ripple(
			23,
			17,
			"#CFF6FF",
			{ from = { 3, 3 }, to = { 17, 17 }, period = 2.8, phase = i / 2, strength = 0.55 }
		)
	end
	b.orbit(23, 17, 21, 7, { "#CFF6FF", "#FFFFFF" }, 1.3, true)
	b.glide(52, 4, -8, 7, "#FFF6EE", { len = 6, period = 3.4, alpha = 0.1, duty = 0.4, tail = true })
	b.glide(
		52,
		30,
		-8,
		33,
		"#FFF6EE",
		{ len = 5, period = 4.2, phase = 0.55, alpha = 0.15, duty = 0.4, tail = true }
	)
end

-- The storm glow behind the Thundercloud: two quick flashes every few seconds over a low glow.
local function stormFlash(t: number): number
	local u = (t / 3.6) % 1
	local first = math.max(0, 1 - math.abs(u - 0.04) / 0.035)
	local second = math.max(0, 1 - math.abs(u - 0.13) / 0.045)
	return 0.6 + 1.8 * math.max(first, 0.75 * second)
end

-- Electric sparks crackling around the storm cloud, rain falling from it and the storm glow flashing.
LOOPS.Thundercloud = function(b)
	b.backlight(23, 15, 16, { colors = { "#C9B8FF", "#FFFFFF" }, steps = 10, gain = 1.4, level = stormFlash })
	for _, s in { { 5, 9, 1.9, 0 }, { 40, 7, 2.3, 0.4 }, { 7, 26, 2.1, 0.7 }, { 38, 25, 1.7, 0.2 } } do
		b.spark(s[1], s[2], "#FFF3A0", s[3], s[4])
	end
	b.particle(14, 22, 1, 2, "#C9D6FF", 0.35, -1, 14, 1.1, 0)
	b.particle(32, 22, 1, 2, "#C9D6FF", 0.35, -1, 14, 1.3, 0.5)
end

-- Tractor-beam rings pulsing down from the saucer and its lights orbiting the rim.
LOOPS.FlyingSaucer = function(b)
	b.backlight(22, 16, 15, { gain = 1.4, rate = 1.3 })
	for i = 0, 2 do
		b.ripple(22, 25, "#B6FFD9", {
			from = { 4, 1 },
			to = { 11, 2.6 },
			period = 2.1,
			phase = i / 3,
			strength = 0.7,
			drop = 9,
		})
	end
	b.orbit(22, 17, 18, 4, { "#FFE45C", "#7CFFB2", "#7FE7FF" }, 2.4)
end

-- Jet-stream streaks rushing past the albatross and sea spray flicking up from below.
LOOPS.Albatross = function(b)
	b.backlight(23, 18, 15, { gain = 1.4, rate = 1.3 })
	for _, s in { { 5, 0, 1.5, 16 }, { 10, 0.4, 1.8, 12 }, { 26, 0.2, 1.4, 14 }, { 31, 0.65, 1.7, 10 } } do
		b.glide(
			56,
			s[1],
			-12,
			s[1],
			WHITE,
			{ len = s[4], period = s[3], phase = s[2], alpha = 0.35, tail = true }
		)
	end
	for _, f in { { 8, 0, 1.6 }, { 22, 0.45, 1.9 }, { 37, 0.75, 1.5 } } do
		b.particle(f[1], 36, 1, 1, "#D9F6FF", 0.1, 3, -8, f[3], f[2], 0.8)
	end
end

-- A warm solar ring breathing around the koi, golden bubbles rising and a sun glint in the corner.
LOOPS.SolarKoi = function(b)
	b.backlight(24, 18, 15, { colors = { "#FF9E6E", "#FFE2C4" }, gain = 1.3, rate = 1.25 })
	b.halo(24, 18, 12, 12, "#FFB067", { thick = 2 })
	for _, s in { { 9, 33, 0 }, { 37, 35, 0.5 }, { 4, 37, 0.25 }, { 42, 36, 0.75 } } do
		b.bubble(s[1], s[2], s[3], { color = "#FFE3A0", rise = 30 })
	end
	b.twinkle(5, 4, "#FFE9A8", 1, 2.2, 0)
end

-- Sky High ------------------------------------------------------------------------------------------------------

-- Starlight currents drifting past the whale, stardust bubbles rising and a star twinkling.
LOOPS.SkyWhale = function(b)
	b.backlight(23, 18, 16, { steps = 8, gain = 1.5, rate = 1 })
	b.glide(54, 5, -10, 4, "#FFF3C9", { len = 18, period = 7, alpha = 0.3, wobble = 1.5 })
	b.glide(54, 30, -10, 31, "#FFF3C9", { len = 16, period = 8, phase = 0.5, alpha = 0.35, wobble = 1.2 })
	for _, s in
		{
			{ 5, 38, "#FFF0B8", 0 },
			{ 40, 37, "#FFFFFF", 0.3 },
			{ 14, 39, "#FFE0A0", 0.55 },
			{ 31, 38, "#FFF6D6", 0.8 },
		}
	do
		b.softBubble(s[1], s[2], s[3], 6.5, s[4])
	end
	b.twinkle(37, 3, "#FFF6D6", 1, 2.4, 1.1)
end

-- Wind-flame wisps swirling around the dragon and flame flecks rising through its pulsing golden aura.
LOOPS.SkyDragon = function(b)
	b.backlight(23, 17, 16, { steps = 8, gain = 1.8, rate = 1.4 })
	b.windArc(10, 4, 8, "#FFD58A", 4.5, 0)
	b.windArc(36, 31, 9, "#FFB866", 5.2, 0.4, true)
	b.windArc(39, 5, 6, "#FFE2A8", 5.8, 0.7)
	for _, f in { { 4, 34, "#FFB347", 0 }, { 41, 33, "#FFD86B", 0.33 }, { 22, 36, "#FF8A3D", 0.66 } } do
		b.particle(f[1], f[2], 1, 1, f[3], 0, 2, -22, 2.8, f[4], 1.2)
	end
end

-- Comet sparks streaming back from the gecko's comet, a comet streak overhead and starlight in orbit.
LOOPS.CometGecko = function(b)
	b.backlight(24, 19, 15, { gain = 1.5, rate = 1.2 })
	for i, c in { "#FFD98A", "#FFF1C2", "#FFB867" } do
		b.particle(15, 11, 1, 1, c, 0, -13, 3 + i, 1.5, (i - 1) / 3, 0.5)
	end
	b.glide(50, -4, 30, 12, "#FFF6D6", { len = 9, period = 3.1, alpha = 0, duty = 0.35, tail = true })
	b.orbit(23, 18, 19, 7, { "#FFF6C2", "#BDF0FF", "#FFFFFF" }, 1.5, true)
end

-- Over The Moon -------------------------------------------------------------------------------------------------

-- Spectral soul-wisps drifting up past the bone dragon in an eerie lunar glow, and two cold stars.
LOOPS.BoneDragon = function(b)
	b.backlight(23, 17, 16, { colors = { "#C9B6FF", "#F6F2FF" }, steps = 8, gain = 1.5, rate = 0.8 })
	for _, w in { { 5, 38, 0, 6 }, { 16, 40, 0.25, 6.8 }, { 30, 39, 0.5, 6.2 }, { 41, 38, 0.75, 7 } } do
		b.flake(w[1], w[2], "#BFFFE6", {
			w = 2.6,
			h = 1.4,
			alpha = 0.3,
			dy = -42,
			period = w[4],
			phase = w[3],
			sway = 1.8,
			rock = 18,
			angle = -90,
			tip = "#8EE8FF",
		})
	end
	b.twinkle(8, 3, "#E9DDFF", 1, 1.9, 0)
	b.twinkle(38, 2, "#E9DDFF", 1, 2.3, 2)
end

-- The angler's lure glowing and pulsing at the tip of its stalk, and deep-space star motes drifting by.
LOOPS.StarAngler = function(b)
	b.backlight(21, 19, 14, { gain = 1.4 })
	local lure = b.softLight(33, 13, 6, 5, "#FFD36B", "#FFF8D6", 2.2, 2.4)
	lure.Name = "LureGlow"
	b.ripple(33, 13, "#FFF3A6", { from = { 1.5, 1.5 }, to = { 7, 7 }, period = 1.6, strength = 0.7 })
	for _, m in
		{
			{ 44, 4, "#FFD9F2", 0, 0.2 },
			{ 6, 30, "#FFFFFF", 0.2, 0.3 },
			{ 40, 33, "#D9CCFF", 0.4, 0.25 },
			{ 14, 3, "#FFE9A8", 0.6, 0.3 },
			{ 25, 34, "#FFFFFF", 0.8, 0.35 },
		}
	do
		b.particle(m[1], m[2], 1, 1, m[3], m[5], -10, -4, 7, m[4], 0.5)
	end
end

-- Crimson mini balloons rising far behind, a high-altitude shimmer drifting across and a pale star.
local MINI_BALLOON = { ".rr.", "rhrr", "rrrr", ".rr.", "..s.", ".s..", "..s." }
LOOPS.RedBalloon = function(b)
	b.backlight(23, 16, 15, { gain = 1.4 })
	for _, m in { { 3, 38, 0, 10 }, { 38, 40, 0.5, 11 }, { 21, 42, 0.25, 9 } } do
		local g = b.sprite(m[1], m[2], MINI_BALLOON, { r = "#C8404F", h = "#E87C86", s = "#8E5560" }, 0.4)
		b.drift(g, m[1], m[2], 2, -50, m[4], m[3], 1)
	end
	b.glide(-10, 4, 56, 3, "#FFD6E8", { len = 14, period = 6, phase = 0.1, alpha = 0.45, wobble = 1 })
	b.glide(-10, 32, 56, 33, "#FFD6E8", { len = 12, period = 7, phase = 0.6, alpha = 0.5, wobble = 1 })
	b.twinkle(41, 5, "#FFE4F1", 1, 2.2, 0.9)
end

-- True Noillirk -------------------------------------------------------------------------------------------------

-- Shooting stars streaking past the sovereign inside a breathing celestial halo, among prism twinkles (over
-- its tier's prism sheen).
LOOPS.AstralSovereign = function(b)
	b.backlight(22, 18, 16, { steps = 8, gain = 1.6, rate = 1.1 })
	b.halo(22, 18, 15, 15, "#FFE27A", { rate = 1.2, low = 0.75, high = 0.4 })
	b.glide(50, -4, 30, 10, "#FFF6D6", { len = 8, period = 3, alpha = 0, duty = 0.3, tail = true })
	b.glide(
		16,
		-4,
		-4,
		12,
		"#A5E8FF",
		{ len = 7, period = 3.7, phase = 0.45, alpha = 0, duty = 0.3, tail = true }
	)
	b.glide(
		52,
		22,
		34,
		38,
		"#F9A8D4",
		{ len = 7, period = 4.1, phase = 0.8, alpha = 0.05, duty = 0.3, tail = true }
	)
	b.twinkle(5, 5, "#FFE27A", 1, 2.4, 0)
	b.twinkle(41, 14, "#A5E8FF", 1, 2.1, 1.6)
	b.twinkle(6, 30, "#F9A8D4", 1, 2.7, 3.1)
end

-- Prestige pets keep their tier's gradient and add a light touch of the wanted pets' treatment.
local PRESTIGE_SCENES: { [string]: (b: any) -> () } = {}

-- A high emerald sky: a soft vignette, a warm emerald backlight breathing behind the Macaw, thin wind ribbons
-- sweeping by on the breeze and tropical feathers (emerald, scarlet, blue) tumbling along with them.
PRESTIGE_SCENES.Macaw = function(b)
	b.vignette("#0A1D17", 0.55)
	b.softLight(23, 18, 15, 8, "#3DBE78", "#D4F5A0", 1.1, 1.7)
	b.windArc(12, 7, 10, "#D5F7E4", 6.5, 0)
	b.windArc(35, 30, 10, "#D5F7E4", 7.5, 0.45, true)
	b.windArc(38, 5, 7, "#BFEFD6", 8.5, 0.75)
	for _, f in
		{
			{ 2, "#34C27A", "#C8F7DA", 7.5, 0, -30, 3 },
			{ 31, "#E5483B", "#FF8A6A", 8.5, 0.35, 25, -3 },
			{ 34, "#3D86E8", "#8CC8FF", 9.5, 0.7, -15, -2 },
		}
	do
		b.flake(-3, f[1], f[2], {
			w = 3,
			h = 1.2,
			alpha = 0.05,
			dx = 52,
			dy = f[7],
			period = f[4],
			phase = f[5],
			sway = 1.2,
			rock = 55,
			angle = f[6],
			tip = f[3],
		})
	end
end

-- A regular pet's backdrop: its tier's gradient (wood-gold for Robux pets), TRUE NOILLIRK's prism sheen, and
-- its prestige scene or its own ambient loop.
local function tierBackdrop(b: any, def: any, kind: string)
	local pair = if def.vip then WOOD_BACKDROP else TIER_BACKDROPS[def.rarity] or TIER_BACKDROPS.GROUNDED
	b.calm(pair[1], pair[2])
	b.tier = def.rarity
	if kind == "prism" then
		b.sheen(7, 0.8)
	end
	local extra = PRESTIGE_SCENES[def.id] or LOOPS[def.id]
	if extra then
		extra(b)
	end
end

--------------------------------------------------------------------------------------------------------------
-- Ornaments: 16-bit crowns resting on the wanted pets' trims, the prestige Macaw's feather crest and the
-- Capybara's tangerine. w x h art pixels, drawn from the top-left; the bottom row sinks CROWN_SEAT px into the
-- card.
--------------------------------------------------------------------------------------------------------------
-- seat: how far this ornament sinks into the card (default CROWN_SEAT), so taller ones still fit.
-- gentle: breathes softly while the card is lit, instead of popping with a sparkle burst.
type Crown = { w: number, h: number, seat: number?, gentle: boolean?, draw: (b: any) -> () }
local CROWNS: { [string]: Crown } = {}

CROWNS.Phoenix = {
	w = 15,
	h = 10,
	draw = function(b)
		local pal = {
			r = "#B91C1C",
			o = "#FF5400",
			y = "#FFD426",
			w = "#FFFFFF",
			g = "#F5B323",
			G = "#FFE27A",
			d = "#7C2D12",
		}
		local tipsA = b.sprite(
			0,
			0,
			{ ".......r.......", "..r....o....r..", "..o...ooo...o..", ".ro..ooyoo..or." },
			pal
		)
		local tipsB = b.sprite(
			0,
			0,
			{ "......r........", "...r..oo.....r.", "..oo..oyo...oo.", ".oo..oyyoo.or.." },
			pal
		)
		b.sprite(0, 4, {
			"roy.ooyyyoo.yor",
			"oyyooyywyyooyyo",
			"oywyyywwwyyywyo",
			"dgggggggggggggd",
			"dgGgwgGogGgwgGd",
			"ddddddddddddddd",
		}, pal)
		b.anim(function(t)
			local first = math.floor(t / 0.16) % 2 == 0
			setShown(tipsA, first)
			setShown(tipsB, not first)
		end)
		-- A radiant pulse: the band's jewels catch the fire one after another.
		for i, x in { 2, 6, 9, 13 } do
			b.blink(b.rect(x, 8, 1, 1, "#FFFBEA"), 3.2, i * 1.1, 0, 1)
		end
		for i, x in { 4, 7, 11 } do
			b.particle(x, 0, 1, 1, if i == 2 then "#FFD426" else "#FF8A3D", 0, 1, -6, 1.1, i * 0.33, 1)
		end
	end,
}

CROWNS.VoidCore = {
	w = 11,
	h = 11,
	seat = 4,
	draw = function(b)
		local glow = b.glow(5.5, 5.5, 5, "#EC4899", 0.6)
		local star = b.group(5.5, 5.5)
		sprite(star, -5.5, -5.5, {
			".....w.....",
			".....p.....",
			".....m.....",
			"....pmp....",
			"...pmwmp...",
			"wpmmwwwmmpw",
			"...pmwmp...",
			"....pmp....",
			".....m.....",
			".....p.....",
			".....w.....",
		}, { p = "#8B5CF6", m = "#EC4899", w = "#FFFFFF" })
		local scale = Instance.new("UIScale")
		scale.Parent = star
		b.anim(function(t)
			local v = wave(t, 3.2, 0)
			setScale(scale, 0.9 + 0.16 * v)
			setAlpha(glow, 0.4 + 0.4 * (1 - v))
		end)
		b.orbit(5, 5, 8, 2.5, { "#FFFFFF", "#C4B5FD", "#F0ABFC" }, 2.2, true)
	end,
}

CROWNS.MoonFisher = {
	w = 15,
	h = 7,
	draw = function(b)
		b.sprite(0, 0, {
			"y.............y",
			"Yd...........dY",
			"Yyd.........dyY",
			".Yyd.......dyY.",
			".YYyyd...dyyYY.",
			"..YYYyyyyyYYY..",
			"....YYYYYYY....",
		}, { Y = "#FFE866", y = "#FFF6C2", d = "#C9A227" })
		-- Stars cradled in the cup: solid pixels, since a translucent glow reads grey on the dark shelf.
		b.twinkle(7, 2, WHITE, 1, 3, 0)
		b.blink(b.rect(4, 2, 1, 1, "#FFE866"), 2.2, 1.1, 0, 0.8)
		b.blink(b.rect(10, 1, 1, 1, "#FFF6C2"), 2.6, 2.4, 0, 0.8)
		b.twinkle(3, -2, "#FFF6C2", 1, 2.4, 1.6)
		b.twinkle(11, -3, "#FFE866", 1, 2.8, 3.1)
	end,
}

CROWNS.NoillirkPrime = {
	w = 17,
	h = 9,
	draw = function(b)
		b.rays(8.5, 4, 3, 13, 1, "#FFE27A", 0.4, 16)
		-- The rose rays turn with the gold ones, 30 degrees behind.
		local tinted = b.rays(8.5, 4, 3, 12, 1, "#F9A8D4", 0.45)
		b.anim(function(t)
			setRotation(tinted, (30 + t * 16) % 360)
		end)
		b.sprite(0, 0, {
			"........W........",
			"...W....m....W...",
			"...G...GGG...G...",
			"..GcG..GGG..GcG..",
			"G.GGG.GGGGG.GGG.G",
			"GGGGGGGGGGGGGGGGG",
			"GLLLLLLLLLLLLLLLG",
			"GGmGGcGGmGGcGGmGG",
			"DDDDDDDDDDDDDDDDD",
		}, { G = "#FACC15", L = "#FFF3A0", D = "#A16207", m = "#EC4899", c = "#38BDF8", W = "#FFFFFF" })
		for i, p in { { 2, 7 }, { 8, 7 }, { 14, 7 } } do
			local glint = b.rect(p[1], p[2], 1, 1, WHITE)
			b.blink(glint, 2.2, i * 2.1, 0, 1)
		end
		b.twinkle(-2, 3, "#FACC15", 1, 2.5, 0)
		b.twinkle(18, 2, "#38BDF8", 1, 2.1, 1.3)
		b.twinkle(13, -1, "#F9A8D4", 1, 2.8, 2.4)
	end,
}

CROWNS.TungTungSahur = {
	w = 15,
	h = 10,
	draw = function(b)
		b.sprite(0, 0, {
			"bb...........bb",
			"bBb.........bBb",
			".bBb.......bBb.",
			"..bBb.....bBb..",
			"...bBb.E.bBb...",
			"....bBEeEBb....",
			".....EeWeE.....",
			"....hhEeEhh....",
			"...hh..E..hh...",
			"..kk.......kk..",
		}, {
			b = "#8A5A2B",
			B = "#D4914B",
			h = "#A86B32",
			k = "#5C3A1E",
			E = "#F2C48D",
			e = "#B8763A",
			W = "#FFE675",
		})
		b.pop(-2, 2, "#FFD426", 1.2, 0)
		b.pop(16, 1, "#FFD426", 1.2, 0.5)
		b.pop(7, -2, "#FFFFFF", 1.6, 0.25)
		-- The bat emblem glints at the crossing.
		b.twinkle(7, 6, WHITE, 1, 2.6, 0.4)
	end,
}

-- The starter's tangerine with its leaf: the same fruit the Capybara carries on its head, outlined in 16-bit.
-- A gentle orange pulse: its peel warms and cools slowly, and its highlight glints now and then.
local PEEL, WARM_PEEL = Color3.fromHex("#F08647"), Color3.fromHex("#FFA866")
CROWNS.Capybara = {
	w = 10,
	h = 9,
	gentle = true,
	draw = function(b)
		local fruit = b.sprite(0, 0, {
			"......gg..",
			"....tggG..",
			"..kkkkkk..",
			".kOwhOOOk.",
			"kOhhOOOOsk",
			"kOhOOOOssk",
			"kOOOOOOssk",
			".kOOssssk.",
			"..kkkkkk..",
		}, {
			k = "#5A2A12",
			O = "#F08647",
			h = "#F7A85C",
			w = "#FFF3DD",
			s = "#C65C2A",
			t = "#6B4A22",
			g = "#78B87C",
			G = "#4E8F56",
		})
		local peel = {}
		for _, f in fruit:GetChildren() do
			if (f :: Frame).BackgroundColor3 == PEEL then
				table.insert(peel, f :: Frame)
			end
		end
		b.anim(function(t)
			local warm = PEEL:Lerp(WARM_PEEL, 0.55 * wave(t, 1.8, 0))
			for _, f in peel do
				setColor(f, warm)
			end
		end)
		b.twinkle(3, 3, WHITE, 1, 1.2, 2.2)
	end,
}

-- The prestige Macaw's crest: three tail feathers, emerald between tropical scarlet and blue, gathered in a
-- small gold clasp. Smaller and simpler than the wanted crowns: a shine runs up its quill now and then and the
-- clasp sparkles, and it breathes softly while the card is lit.
CROWNS.Macaw = {
	w = 11,
	h = 9,
	gentle = true,
	draw = function(b)
		b.sprite(0, 0, {
			".....L.....",
			"....ELD....",
			".o.EELDD.c.",
			"oRrEELDDcBb",
			".RRrELDcBB.",
			"..RrELDcB..",
			"...rELDB...",
			"...yYWYy...",
			"....yyy....",
		}, {
			L = "#C8F7DA",
			E = "#34C27A",
			D = "#1B7F4F",
			o = "#FF8A6A",
			R = "#E5483B",
			r = "#A42B2B",
			c = "#8CC8FF",
			B = "#3D86E8",
			b = "#22489A",
			Y = "#F6C945",
			y = "#B8861B",
			W = "#FFF0A0",
		})
		local shine = b.rect(5, 6, 1, 1, WHITE, 1)
		b.anim(function(t)
			local k = ((t / 2.6) % 1) / 0.35
			setShown(shine, k < 1)
			if k < 1 then
				place(shine, 5, 6 - 6 * k)
				setAlpha(shine, 0.15 + 0.85 * (1 - math.sin(k * math.pi)) ^ 2)
			end
		end)
		b.blink(b.rect(5, 7, 1, 1, WHITE), 2.4, 1.3, 0.1, 1)
	end,
}

--------------------------------------------------------------------------------------------------------------
-- Accents: small touches drawn above the portrait of each wanted pet.
--------------------------------------------------------------------------------------------------------------
local ACCENTS: { [string]: (b: any, art: GuiObject, layer: Frame, always: { Anim }) -> () } = {}

-- Spark particles circling the Phoenix.
ACCENTS.Phoenix = function(b)
	b.orbit(23, 19, 20, 6, { "#FFD426", "#FF8A3D", "#FFF3B0", "#FF5400" }, 1.4)
end

-- Dark-star micro-sparkles riding purple orbit trails.
ACCENTS.VoidCore = function(b)
	b.ring(23, 18, 19, 5, "#A78BFA", 1, 0.55)
	b.orbit(23, 18, 19, 5, { "#F5D0FE", "#C4B5FD", "#E9D5FF" }, -1.1, true)
	b.twinkle(7, 27, "#C4B5FD", 1, 2.6, 0.5)
	b.twinkle(40, 8, "#F5D0FE", 1, 2.2, 2.1)
end

-- A golden star-lure sparkling on the end of the fishing line, two tiny lunar sparkles shimmering by it.
ACCENTS.MoonFisher = function(b, art, layer, always)
	local lure = art:FindFirstChild("Lure", true) :: GuiObject?
	local halo = b.glow(0, 0, 2, "#FFE866", 0.55)
	local star = b.twinkle(0, 0, "#FFE866", 2, 4, 0)
	local sparkles = { b.rect(0, 0, 1, 1, "#FFF6C2"), b.rect(0, 0, 1, 1, WHITE) }
	b.blink(sparkles[1], 4.6, 0, 0, 1)
	b.blink(sparkles[2], 4.6, math.pi, 0, 1)
	table.insert(always, function()
		if lure and lure.AbsoluteSize.X > 0 then
			local at = lure.AbsolutePosition + lure.AbsoluteSize / 2 - layer.AbsolutePosition
			local x, y = math.round(at.X), math.round(at.Y)
			setPosition(star, x, y)
			setPosition(halo, x - 2 * P, y - 2 * P)
			setPosition(sparkles[1], x + 3 * P, y - 3 * P)
			setPosition(sparkles[2], x - 3 * P, y + 2 * P)
		end
	end)
end

-- A golden star-halo and prism sparkles circling the mascot.
ACCENTS.NoillirkPrime = function(b)
	b.orbit(23, 6, 8, 2, { "#FACC15", "#FDE68A", "#FACC15", "#FFF3A0", "#FACC15", "#FDE68A" }, 1.6)
	b.orbit(23, 19, 21, 7, { "#F472B6", "#38BDF8", "#FACC15" }, -1, true)
end

-- Comic impact sparks around the bat and the feet.
ACCENTS.TungTungSahur = function(b)
	b.pop(18, 33, "#FFD426", 0.9, 0)
	b.pop(28, 33, "#FFFFFF", 0.9, 0.5)
	b.pop(33, 9, "#FFD426", 1.1, 0.3)
	b.pop(37, 15, "#FFFFFF", 1.1, 0.8)
end

-- Largest Arcade size from 12 down to 9 that keeps the name on one line inside the plate.
local function nameSize(text: string): number
	local size = 12
	while
		size > 9
		and TextService:GetTextSize(text, size, Theme.Title, Vector2.new(10000, 10000)).X > CARD_WIDTH - 4
	do
		size -= 1
	end
	return size
end

export type Decoration = {
	gradients: { UIGradient },
	select: (on: boolean) -> (),
}

-- A card-shaped layer of the top edge: the card's width and rounded corners, EDGE px tall.
local function edgeLayer(parent: Instance, name: string, c: Color3, zIndex: number): Frame
	local f = box(parent, 0, 0, W, EDGE / P, c)
	f.Name = name
	f.ZIndex = zIndex
	round(f, CORNER)
	return f
end

-- The same colours lifted towards white (a selected rim).
local function lighter(colors: ColorSequence, amount: number): ColorSequence
	local keys = {}
	for _, key in colors.Keypoints do
		table.insert(keys, ColorSequenceKeypoint.new(key.Time, key.Value:Lerp(WHITE, amount)))
	end
	return ColorSequence.new(keys)
end

-- A point on the prism's slow loop through gold, magenta and cyan (u in turns).
local function prismAt(u: number): Color3
	local n = #PRISM_COLORS
	local x = (u % 1) * n
	local i = math.floor(x)
	return PRISM_COLORS[i + 1]:Lerp(PRISM_COLORS[(i + 1) % n + 1], x - i)
end

-- Dresses a pet card (a 92 x 96 Shop button holding Preview's portrait `art`): backdrop, tier trim and glow,
-- nameplate, rim and ornament, plus hover and selection lights. The returned gradients join the shelf's
-- shimmer.
function CardArt.decorate(card: GuiButton, owner: GuiObject, def: any, art: GuiObject): Decoration
	local id: string = def.id
	local kind, tint = CardArt.style(def)
	local wanted = CardArt.WANTED[id] == true
	local prestige = CardArt.PRESTIGE[id] == true
	local gradients: { UIGradient } = {}
	local anims: { Anim } = {}
	local always: { Anim } = {}

	-- The backdrop behind the portrait: a rich scene for the wanted pets, the tier's gradient for the others.
	local backdrop = box(card, 0, TOP / P, W, H)
	backdrop.Name = "Backdrop"
	backdrop.ClipsDescendants = true
	backdrop.ZIndex = 2
	local scene = painter(backdrop, anims)
	local draw = BACKDROPS[id]
	if draw then
		draw(scene)
	else
		tierBackdrop(scene, def, kind)
	end
	local top: Color3 = scene.top or CardArt.PLATE

	-- The top edge: the tier colour, a 1 px highlight on its top row (the bevel) and, from TRIM px down, the
	-- backdrop's own top colour, so a slim trim sits right on the scene and follows the rounded corners.
	local trim = box(card, 0, 0, W, EDGE / P)
	trim.Name = "TierTrim"
	trim.ZIndex = 1
	local trimBase = edgeLayer(trim, "Base", tint, 1)
	if kind ~= "solid" then
		trimBase.BackgroundColor3 = WHITE
		table.insert(gradients, gradient(trimBase, if kind == "prism" then PRISM else WOOD_LINE, nil, 0))
	end
	gradient(edgeLayer(trim, "Bevel", WHITE, 2), nil, BEVEL_FADE, 90)
	gradient(edgeLayer(trim, "Cap", top, 3), nil, CAP_FADE, 90)

	-- The tier glow: the trim's colour fading softly down over the scene (TRUE NOILLIRK's cycles the prism).
	local glow = box(card, 0, 0, W, GLOW / P, tint, GLOW_REST)
	glow.Name = "TierGlow"
	glow.ZIndex = 3
	round(glow, CORNER)
	gradient(glow, nil, GLOW_FADE, 90)

	-- The nameplate, rounded at the bottom; its top tucks under the backdrop.
	local plate = box(card, 0, (PLATE_TOP - 6) / P, W, (CARD_HEIGHT - PLATE_TOP + 6) / P, CardArt.PLATE)
	plate.Name = "Nameplate"
	plate.ZIndex = 1
	round(plate, CORNER)
	local bevel = box(plate, 0, 3, W, 0.5, WHITE, 0.9)
	bevel.Name = "Bevel"

	art.ZIndex = 4

	local accent = ACCENTS[id]
	if accent then
		local layer = box(card, 0, TOP / P, W, H)
		layer.Name = "Accent"
		layer.ClipsDescendants = true
		layer.ZIndex = 5
		accent(painter(layer, anims), art, layer, always)
	end

	local name = Instance.new("TextLabel")
	name.Name = "ItemName"
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(2, NAME_TOP)
	name.Size = UDim2.fromOffset(CARD_WIDTH - 4, 16)
	name.Font = Theme.Title
	name.Text = def.name or id
	name.TextSize = nameSize(name.Text)
	name.TextColor3 = Color3.fromHex(NAME_COLORS[id] or NAME_COLOR)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextYAlignment = Enum.TextYAlignment.Center
	name.ZIndex = 6
	name.Active = false
	name.Interactable = false
	name.Parent = card
	if id == "NoillirkPrime" then
		table.insert(gradients, gradient(name, NAME_PRISM, nil, 0))
	end

	local crownScale: UIScale? = nil
	local crownHeight = 0
	local spec = CROWNS[id]
	local gentle = spec ~= nil and spec.gentle == true
	if spec then
		local crown = Instance.new("Frame")
		crown.Name = "Crown"
		crown.BackgroundTransparency = 1
		crown.AnchorPoint = Vector2.new(0.5, 1)
		crown.Position = UDim2.new(0.5, 0, 0, spec.seat or CROWN_SEAT)
		crown.Size = UDim2.fromOffset(spec.w * P, spec.h * P)
		crown.ZIndex = 8
		crown.Active = false
		crown.Interactable = false
		crown.Parent = card
		local scale = Instance.new("UIScale")
		scale.Parent = crown
		crownScale, crownHeight = scale, spec.h * P - (spec.seat or CROWN_SEAT)
		spec.draw(painter(crown, anims))
	end

	-- The rim: a 1 px tint of the tier colour (stronger on the prestige pets, a full 2 px on the wanted pets)
	-- that brightens smoothly when the card is hovered, and thickens and lightens when it is selected.
	local stroke = card:FindFirstChildOfClass("UIStroke")
	local rimGradient: UIGradient? = nil
	local rimColors = if kind == "prism" then PRISM elseif kind == "wood" then WOOD_LINE else nil
	local rimLit = if rimColors then lighter(rimColors, 0.3) else nil
	if stroke then
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		if rimColors then
			rimGradient = gradient(stroke, rimColors, nil, 0)
			table.insert(gradients, rimGradient :: UIGradient)
		end
	end
	local hovered, selected, lit = false, false, false
	local function paintRim(instant: boolean?)
		if not stroke then
			return
		end
		local goal: { [string]: any } = {
			Thickness = (if wanted then 2 else 1) + (if selected then 1 else 0),
			Transparency = if wanted or selected
				then 0
				elseif hovered then (if prestige then 0 else RIM_HOVER)
				elseif prestige then RIM_PRESTIGE
				else RIM_REST,
			Color = if rimColors
				then WHITE
				else tint:Lerp(WHITE, if selected then 0.3 elseif hovered then 0.12 else 0),
		}
		if rimGradient and rimColors and rimLit then
			rimGradient.Color = if selected then rimLit else rimColors
		end
		if instant or Screen.reduceMotion then
			for key, value in goal do
				(stroke :: any)[key] = value
			end
		else
			TweenService:Create(stroke, RIM_EASE, goal):Play()
		end
	end
	paintRim(true)

	-- Hover and selection lights, built on first use: a ring that pulses out from the frame and, on the wanted
	-- pets, a burst of sparkles from the crown. The rim and the trim's glow brighten with them.
	local lights: Lights? = nil
	local glowLevel = 0
	local glowColor = if kind == "solid"
		then tint
		elseif kind == "wood" then WOOD_SHEEN
		else Color3.fromHex("#F5D0FE")
	local function ensureLights(): Lights
		if lights then
			return lights
		end
		local ring = Instance.new("Frame")
		ring.Name = "PulseRing"
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(1, 1)
		ring.Visible = false
		ring.ZIndex = 0
		ring.Active = false
		ring.Interactable = false
		round(ring, UDim.new(0, 8))
		local ringStroke = Instance.new("UIStroke")
		ringStroke.Color = glowColor
		ringStroke.Thickness = 2
		ringStroke.Parent = ring
		local ringScale = Instance.new("UIScale")
		ringScale.Parent = ring
		ring.Parent = card
		local sparks = {}
		if wanted then
			for i = 1, 6 do
				local s = Instance.new("Frame")
				s.Name = "Spark"
				s.BorderSizePixel = 0
				s.AnchorPoint = Vector2.new(0.5, 0.5)
				s.Size =
					UDim2.fromOffset(P * (if i % 3 == 0 then 2 else 1), P * (if i % 3 == 0 then 2 else 1))
				s.BackgroundColor3 = if i % 2 == 0 then WHITE else glowColor
				s.Visible = false
				s.ZIndex = 9
				s.Active = false
				s.Interactable = false
				s.Parent = card
				table.insert(sparks, s)
			end
		end
		local made = { ring = ring, ringScale = ringScale, ringStroke = ringStroke, sparks = sparks }
		lights = made
		return made
	end
	local function pulse()
		local l = ensureLights()
		if Screen.reduceMotion then
			return
		end
		local out = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		l.ring.Visible = true
		l.ringScale.Scale = 1
		l.ringStroke.Transparency = if wanted then 0.1 elseif prestige then 0.3 else 0.5
		TweenService:Create(l.ringScale, out, { Scale = 1.1 }):Play()
		local fade = TweenService:Create(l.ringStroke, out, { Transparency = 1 })
		fade.Completed:Once(function()
			l.ring.Visible = false
		end)
		fade:Play()
		if crownScale and not gentle then
			crownScale.Scale = 1
			TweenService:Create(
				crownScale,
				TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
				{ Scale = 1.18 }
			):Play()
		end
		local origin = Vector2.new(CARD_WIDTH / 2, if crownScale then -crownHeight / 2 else 2)
		for i, s in l.sparks do
			local angle = math.rad(-90 + (i - 3.5) * 32)
			local dist = 16 + (i % 2) * 8
			s.Position = UDim2.fromOffset(origin.X, origin.Y)
			s.BackgroundTransparency = 0
			s.Visible = true
			TweenService:Create(s, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(
					origin.X + math.cos(angle) * dist,
					origin.Y + math.sin(angle) * dist
				),
				BackgroundTransparency = 1,
			}):Play()
		end
	end
	local function update()
		local on = hovered or selected
		if on ~= lit then
			lit = on
			ensureLights()
			if on then
				pulse()
			end
		end
	end
	local function hover(on: boolean)
		if hovered ~= on then
			hovered = on
			paintRim()
			update()
		end
	end
	card.MouseEnter:Connect(function()
		hover(true)
	end)
	card.MouseLeave:Connect(function()
		hover(false)
	end)
	card.SelectionGained:Connect(function()
		hover(true)
	end)
	card.SelectionLost:Connect(function()
		hover(false)
	end)

	-- One clock for the backdrop, accents and ornament. Its loops redraw up to 30 times a second (neighbouring
	-- cards on alternate frames), plenty for drifting motes and slow pulses at half the cost. Reduce Motion
	-- stops it on the rest frame (time zero), the same still for every card however long it had run, and the
	-- card picks up from there when motion returns; the lure tracker and the light levels keep running.
	local t, resting, seen = 0, false, os.clock()
	staggered = not staggered
	local pending = if staggered then DRAW_STEP / 2 else 0
	local function drawAt(at: number)
		for _, step in anims do
			step(at)
		end
		if kind == "prism" then
			setColor(glow, prismAt(at / 9))
		end
	end
	Preview.animate(backdrop, owner, function(dt: number)
		if Screen.reduceMotion then
			if not resting then
				resting, t = true, 0
				drawAt(0)
			end
		else
			resting = false
			t += dt
			pending += dt
			if pending >= DRAW_STEP - 0.001 then
				pending = math.min(pending - DRAW_STEP, DRAW_STEP / 2)
				drawAt(t)
			end
		end
		-- (Not on the first call, made while the shelf is still being built: the Moon Fisher's lure tracker reads
		-- AbsolutePosition, which there forces a layout of the whole half-built screen. The first frame on screen
		-- places it before anything is drawn.)
		if dt > 0 then
			for _, step in always do
				step(t)
			end
		end
		-- The lights ease by the real time since this card last ran: Preview skips cards scrolled out of view,
		-- so one that comes back after its light went out shows it settled, not still fading.
		local now = os.clock()
		local step = math.max(dt, now - seen)
		seen = now
		local target = if lit then 1 else 0
		glowLevel = if Screen.reduceMotion
			then target
			else glowLevel + (target - glowLevel) * math.min(1, step * 10)
		setAlpha(glow, GLOW_REST + (GLOW_LIT - GLOW_REST) * glowLevel)
		if gentle and crownScale then
			setScale(crownScale, if Screen.reduceMotion then 1 else 1 + 0.06 * glowLevel * wave(t, 3.4, 0))
		end
	end)

	return {
		gradients = gradients,
		select = function(on: boolean)
			if selected ~= on then
				selected = on
				paintRim()
				update()
			end
		end,
	}
end

return CardArt
