--!strict
-- Noillirk shelf pet cards. Every pet card is a rounded 16-bit face: a slim bevelled trim in its climb-tier
-- colour that glows softly down into the card, a matching rim, a backdrop behind the portrait and a dark
-- nameplate that carries only the pet's name. Regular pets sit on calm two-tone gradients, eight of them with
-- a small ambient loop of their own. The five most wanted pets (Phoenix, Void Core, Moon Fisher, Noillirk
-- Prime, Tung-Tung Sahur) keep rich animated scenes, a crowning ornament and an accent around the portrait,
-- so they stand out as the goals; the starter Capybara wears its tangerine on the frame. Hovering or
-- selecting a card brightens its rim and glow. The pets themselves are drawn by Preview and never changed here.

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
-- Regular pets' rims at rest and on hover (transparency); the wanted pets' rims are always full.
local RIM_REST, RIM_HOVER = 0.5, 0.12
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
local RIM_EASE = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- The pets players chase most: these keep rich scenes and wear crowns.
CardArt.WANTED =
	{ Phoenix = true, VoidCore = true, MoonFisher = true, NoillirkPrime = true, TungTungSahur = true }
local NAME_COLORS: { [string]: string } = {
	Phoenix = "#FFF1C2",
	VoidCore = "#FFD6F0",
	MoonFisher = "#FFF3B8",
	NoillirkPrime = "#FFFFFF",
	TungTungSahur = "#F4C98F",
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

-- Snaps to the art-pixel grid, so moving bits step like 16-bit sprites.
local function place(f: GuiObject, x: number, y: number)
	f.Position = UDim2.fromOffset(math.round(x) * P, math.round(y) * P)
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

-- A plus-shaped star that swells from a dot to a cross and back.
local function twinkle(
	parent: Instance,
	anims: { Anim },
	x: number,
	y: number,
	c: any,
	size: number,
	rate: number,
	phase: number
): Frame
	local g = box(parent, x, y, 0, 0)
	local core = box(g, 0, 0, 1, 1, c)
	local arms = {}
	for _, a in { { -size, 0, size, 1 }, { 1, 0, size, 1 }, { 0, -size, 1, size }, { 0, 1, 1, size } } do
		table.insert(arms, box(g, a[1], a[2], a[3], a[4], c))
	end
	table.insert(anims, function(t)
		local v = wave(t, rate, phase)
		core.BackgroundTransparency = 0.6 * (1 - v)
		for _, arm in arms do
			arm.Visible = v > 0.4
			arm.BackgroundTransparency = 0.2 + 0.6 * (1 - v)
		end
	end)
	return g
end

local NOTE = { ".##", ".#.", ".#.", "##.", "##." }

-- Drawing kit for one layer: coordinates are art pixels from the layer's top-left. Moving parts add an
-- animation step to `anims`; `b.top` remembers the colour along the top of the layer's background.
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
	function b.twinkle(x: number, y: number, c: any, size: number, rate: number, phase: number): Frame
		return twinkle(layer, anims, x, y, c, size, rate, phase)
	end
	-- Fades a frame in and out on a loop (glows, glints, bulbs).
	function b.blink(f: GuiObject, rate: number, phase: number, low: number?, high: number?)
		local lo, hi = low or 0, high or 1
		anim(function(t)
			f.BackgroundTransparency = lo + (hi - lo) * (1 - wave(t, rate, phase))
		end)
	end
	-- A 16-bit cloud with a flat base whose top-left is (x, y); puffs rise one pixel above it.
	function b.cloud(x: number, y: number, w: number, c: any, shade: any?): Frame
		local g = box(layer, x, y, 0, 0)
		box(g, math.floor(w * 0.15), 0, math.max(2, math.floor(w * 0.3)), 1, c)
		box(g, math.floor(w * 0.5), -1, math.max(2, math.floor(w * 0.28)), 2, c)
		box(g, 1, 1, w - 2, 1, c)
		box(g, 0, 2, w, 2, c)
		if shade then
			box(g, 1, 4, w - 2, 1, shade)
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
				f.BackgroundTransparency = bases[i] + (1 - bases[i]) * fade
			end
		end)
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
	-- A bubble: a pale ring-dot with a glint, rising and wobbling.
	function b.bubble(x: number, y: number, phase: number)
		local g = box(layer, x, y, 0, 0)
		local body = box(g, 0, 0, 2, 2, "#D6F6FF", 0.55)
		round(body, UDim.new(0.5, 0))
		local glint = box(g, 0, 0, 1, 1, WHITE, 0.15)
		b.mover(g, { body, glint }, x, y, 0, -26, 4.6, phase, 1)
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
			body.BackgroundTransparency = 0.7 + 0.3 * fade
			rim.Transparency = 0.3 + 0.7 * fade
			glint.BackgroundTransparency = 0.15 + 0.85 * fade
		end)
	end
	function b.spin(obj: GuiObject, rate: number): GuiObject
		anim(function(t)
			obj.Rotation = t * rate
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
	-- Particles that circle a point on a tilted orbit; ones behind the pet hide.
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
			local head = box(layer, 0, 0, 1, 1, c)
			local tail = if trail then box(layer, 0, 0, 1, 1, c, 0.55) else nil
			anim(function(t)
				local a = t * speed + (k - 1) * 2 * math.pi / n
				local front = math.sin(a) > -0.3
				head.Visible = front
				place(head, cx + rx * math.cos(a), cy + ry * math.sin(a))
				if tail then
					local back = a - 0.25 * math.sign(speed)
					tail.Visible = front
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
			core.Visible = u < 0.3
			for _, f in small do
				f.Visible = u < 0.3
			end
			for _, f in big do
				f.Visible = u > 0.08 and u < 0.2
			end
		end)
		core.ZIndex, small[1].ZIndex, small[2].ZIndex = 2, 1, 1
	end
	return b
end

--------------------------------------------------------------------------------------------------------------
-- Backdrops. Art pixels: 46 wide, 36 tall; the portrait covers the middle. The five wanted pets keep rich
-- scenes so they stand out as the goals; every other pet sits on a calm two-tone gradient.
--------------------------------------------------------------------------------------------------------------
local BACKDROPS: { [string]: (b: any) -> () } = {}

-- Roaring fire under a turning sunburst, a heat aura behind the wings and rising embers.
BACKDROPS.Phoenix = function(b)
	b.sky({ "#2E0707", "#4A0C08", "#6E160A", "#94230C", "#B8360E", "#D44E10" })
	b.rays(23, 19, 6, 32, 3, "#FF8A3D", 0.62, 8)
	b.glow(23, 19, 17, "#FF7A1A", 0.62)
	b.glow(23, 19, 12, "#FFB547", 0.58)
	b.glow(23, 19, 7, "#FFE08A", 0.62)
	for i = 0, 7 do
		local x = i * 6 - 1
		local outer = b.rect(x, H - 3, 5, 3, "#FF5400")
		local inner = b.rect(x + 1, H - 2, 3, 2, "#FFD426")
		local core = b.rect(x + 2, H - 1, 1, 1, "#FFF6D0")
		b.anim(function(t)
			local h = 3 + math.round(3 * wave(t, 6 + i % 3, i * 1.7))
			outer.Position, outer.Size = UDim2.fromOffset(x * P, (H - h) * P), UDim2.fromOffset(5 * P, h * P)
			inner.Position, inner.Size =
				UDim2.fromOffset((x + 1) * P, (H - h + 2) * P), UDim2.fromOffset(3 * P, (h - 2) * P)
			core.Position, core.Size =
				UDim2.fromOffset((x + 2) * P, (H - h + 3) * P), UDim2.fromOffset(P, math.max(1, h - 3) * P)
		end)
	end
	for i, x in { 4, 11, 19, 28, 36, 42 } do
		b.particle(x, 32, 1, 1, if i % 2 == 0 then "#FFD426" else "#FF8A3D", 0, 3, -30, 2.6, i * 0.17, 1.5)
	end
end

-- Deep space: violet nebulae, lensing rings and a swirling accretion disk.
BACKDROPS.VoidCore = function(b)
	b.sky({ "#04020C", "#080418", "#0E0726", "#120930", "#0E0726", "#080418" })
	b.glow(8, 7, 11, "#6D28D9", 0.7)
	b.glow(40, 30, 12, "#BE185D", 0.72)
	b.glow(39, 5, 7, "#1D4ED8", 0.78)
	b.glow(23, 18, 14, "#A855F7", 0.5)
	b.glow(23, 18, 8, "#F0ABFC", 0.5)
	b.stars(
		{ { 3, 3 }, { 15, 2 }, { 30, 4 }, { 44, 12 }, { 2, 30 }, { 18, 33 }, { 36, 34 }, { 44, 26 } },
		WHITE,
		0.3
	)
	b.twinkle(12, 9, WHITE, 1, 2.4, 0)
	b.twinkle(35, 28, "#F5D0FE", 1, 1.9, 1.8)
	b.ring(23, 18, 21, 21, "#C4B5FD", 1, 0.7)
	b.ring(23, 18, 16, 16, "#E9D5FF", 1, 0.78)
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
		swirl.Rotation = (t * 50) % 360
	end)
end

-- A midnight sky of constellations over moonlit clouds.
BACKDROPS.MoonFisher = function(b)
	b.sky({ "#0A0D2C", "#0F1340", "#141A52", "#1A2163", "#212973" })
	for _, shape in { { { 3, 4 }, { 8, 2 }, { 13, 5 }, { 11, 10 } }, { { 33, 3 }, { 38, 6 }, { 43, 3 } } } do
		for i = 2, #shape do
			local a, z = shape[i - 1], shape[i]
			b.line(a[1] + 0.5, a[2] + 0.5, z[1] + 0.5, z[2] + 0.5, 0.5, "#C9D4FF", 0.72)
		end
		b.stars(shape, "#E6ECFF")
	end
	b.stars({ { 20, 3 }, { 27, 8 }, { 41, 12 }, { 3, 15 }, { 24, 1 } }, WHITE, 0.4)
	b.twinkle(18, 11, WHITE, 1, 2.2, 0.5)
	b.twinkle(44, 9, "#FFF6C2", 1, 1.8, 2)
	b.cloud(-3, 29, 16, "#5A66A6", "#3A447F")
	b.cloud(30, 30, 18, "#5A66A6", "#3A447F")
	b.rect(0, 33, W, 3, "#3A447F")
	b.rect(1, 29, 10, 1, "#8C96D0")
	b.rect(32, 30, 11, 1, "#8C96D0")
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
			ribbon.Rotation = math.deg(math.atan2(r[4] - r[2], r[3] - r[1])) + math.sin(t * 0.9 + i * 2) * 6
		end)
	end
	b.anim(function(t)
		shine.Offset = Vector2.new(math.sin(t * 0.8) * 0.25, 0)
	end)
	b.stars({ { 4, 4 }, { 16, 2 }, { 28, 6 }, { 44, 3 }, { 2, 18 }, { 44, 20 }, { 14, 34 } }, WHITE, 0.3)
	b.twinkle(10, 8, "#FACC15", 1, 2.3, 0)
	b.twinkle(36, 4, "#FDE68A", 1, 1.9, 1.5)
	b.twinkle(41, 24, "#FACC15", 1, 2.6, 2.6)
	b.twinkle(5, 30, "#FDE68A", 1, 2.1, 3.7)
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
			dash.Visible = (t / 0.9 + i * 0.25) % 1 < 0.45
		end)
	end
	b.note(3, 24, "#FFF3D6", 0)
	b.note(40, 22, "#FFF3D6", 0.5)
	b.note(36, 8, "#FFE675", 0.25)
	b.particle(9, 30, 1, 1, "#FFE675", 0, 2, -14, 1.8, 0.1, 1)
	b.particle(36, 31, 1, 1, "#FFFFFF", 0, -2, -14, 2.1, 0.6, 1)
end

-- Calm backdrops: a muted, low-saturation gradient per pet (top, bottom), picked so the pet reads crisply
-- against it and neighbouring cards differ.
local CALM: { [string]: { string } } = {
	Capybara = { "#547983", "#2B3E46" },
	Krill = { "#41648B", "#1F3047" },
	SkyFrog = { "#715879", "#392C3F" },
	Snail = { "#55678B", "#2B354A" },
	Ladybug = { "#5A775E", "#2B3B2E" },
	Squirrel = { "#555C8B", "#2A2C47" },
	Bumblebee = { "#6F5A39", "#25211D" },
	Balloon = { "#5A6787", "#30374B" },
	Monarch = { "#A7867B", "#333557" },
	MossTurtle = { "#3D6C71", "#193033" },
	Macaw = { "#5B778F", "#30404F" },
	HotAirBalloon = { "#626893", "#343751" },
	Dragonfly = { "#7E6370", "#43323C" },
	Owl = { "#3E476F", "#1B1E32" },
	NimbusAlpaca = { "#665B8F", "#3A3252" },
	GoldenEagle = { "#597291", "#2D3A4D" },
	Stork = { "#80606B", "#47333B" },
	Airship = { "#52707A", "#2A3A41" },
	JellyPuff = { "#675F95", "#3A3659" },
	Axolotl = { "#3D6A71", "#1D3539" },
	CloudShiba = { "#5B7A9A", "#324458" },
	PrismOwl = { "#44536A", "#212936" },
	Satellite = { "#303655", "#141624" },
	Thundercloud = { "#517285", "#2A3B47" },
	FlyingSaucer = { "#4B406D", "#231D34" },
	Albatross = { "#516485", "#2A3347" },
	SolarKoi = { "#36456D", "#181F34" },
	SkyWhale = { "#6A536E", "#382B3B" },
	SkyDragon = { "#4E527E", "#262840" },
	CometGecko = { "#504064", "#251D2F" },
	BoneDragon = { "#5A3F52", "#2B1D27" },
	StarAngler = { "#28545D", "#11272C" },
	RedBalloon = { "#5B333A", "#1F191A" },
	AstralSovereign = { "#375562", "#19272E" },
}

-- Small ambient loops on eight of the calm cards, each its own, kept light and slow.
local LOOPS: { [string]: (b: any) -> () } = {}

-- Soft pollen motes drifting slowly up.
LOOPS.Ladybug = function(b)
	for _, m in { { 8, 34, "#FFF6DA", 0 }, { 37, 32, "#F3D98B", 0.36 }, { 22, 36, "#FFEFC2", 0.68 } } do
		b.particle(m[1], m[2], 1, 1, m[3], 0.1, 3, -30, 7, m[4], 1.2)
	end
end

-- A warm golden backlight breathing behind the bee (three soft steps, brightest at the centre), and two
-- honey sparkles floating by.
LOOPS.Bumblebee = function(b)
	for _, g in { { 12, "#F4B03C", 0.86, 0.93 }, { 8.5, "#F8BE4A", 0.81, 0.9 }, { 5, "#FFD36A", 0.73, 0.85 } } do
		b.blink(b.glow(23, 18, g[1], g[2], g[4]), 1.3, 0, g[3], g[4])
	end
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
	for _, s in { { 8, 0, 6.5 }, { 27, 0.5, 7.5 } } do
		local y, phase, period = s[1], s[2], s[3]
		local breeze = b.line(0, 0, 14, 0, 0.5, "#FFE6CC", 1)
		gradient(breeze, nil, FADE_ENDS, 0)
		b.anim(function(t)
			local u = (t / period + phase) % 1
			breeze.Position = UDim2.fromOffset((u * 62 - 8) * P, (y + math.sin(u * 6.283) * 1.5) * P)
			breeze.BackgroundTransparency = 0.5 + 0.5 * (1 - math.sin(u * math.pi)) ^ 2
		end)
	end
	b.particle(10, 27, 1, 1, "#F6B26B", 0.15, 12, -9, 5.4, 0, 1)
	b.particle(31, 13, 1, 1, "#FFD9A0", 0.2, 9, -7, 6.2, 0.5, 1)
end

-- A slow water ripple spreading out behind the turtle, two rings apart.
LOOPS.MossTurtle = function(b)
	for i = 0, 1 do
		local ring, stroke = b.ring(23, 27, 5, 1.5, "#9AD3CF", 1, 1)
		b.anim(function(t)
			local u = (t / 4.4 + i * 0.5) % 1
			local rx, ry = 5 + 17 * u, 1.5 + 4.5 * u
			ring.Position = UDim2.fromOffset((23 - rx) * P, (27 - ry) * P)
			ring.Size = UDim2.fromOffset(2 * rx * P, 2 * ry * P)
			stroke.Transparency = 1 - 0.6 * math.sin(math.min(1, u * 4) * math.pi / 2) * (1 - u)
		end)
	end
end

-- Two small translucent balloons rising slowly far behind.
LOOPS.RedBalloon = function(b)
	for _, m in { { 6, 38, 0 }, { 36, 40, 0.5 } } do
		local g = b.sprite(
			m[1],
			m[2],
			{ ".rr.", "rhrr", "rrrr", ".rr.", "..s.", ".s..", "..s." },
			{ r = "#C8404F", h = "#E87C86", s = "#8E5560" },
			0.5
		)
		local fades = {}
		for _, f in g:GetChildren() do
			table.insert(fades, f :: Frame)
		end
		b.mover(g, fades, m[1], m[2], 2, -50, 10, m[3], 1)
	end
end

-- A warm sun halo around the koi: a thin ring of light that breathes, and two small bubbles rising.
LOOPS.SolarKoi = function(b)
	local halo, light = b.ring(24, 18, 12, 12, "#FFB067", 2, 0.62)
	b.anim(function(t)
		local v = wave(t, 1.25, 0)
		local r = 12 + 0.75 * v
		halo.Position = UDim2.fromOffset((24 - r) * P, (18 - r) * P)
		halo.Size = UDim2.fromOffset(2 * r * P, 2 * r * P)
		light.Transparency = 0.62 - 0.28 * v
	end)
	b.bubble(9, 33, 0)
	b.bubble(37, 35, 0.5)
end

-- Soft pastel bubbles floating gently up.
LOOPS.JellyPuff = function(b)
	for _, s in { { 7, 36, "#FFC9E3", 0 }, { 38, 34, "#D8CCFF", 0.36 }, { 21, 38, "#C8F1EA", 0.7 } } do
		b.softBubble(s[1], s[2], s[3], 7, s[4])
	end
end

for id, pair in CALM do
	local loop = LOOPS[id]
	BACKDROPS[id] = function(b)
		b.calm(pair[1], pair[2])
		if loop then
			loop(b)
		end
	end
end

-- Any pet without its own backdrop: a calm gradient of its tier colour, darkened.
local function fallback(b: any, tint: Color3)
	b.calm(tint:Lerp(CardArt.PLATE, 0.6), tint:Lerp(CardArt.PLATE, 0.85))
end

function CardArt.hasBackdrop(id: string): boolean
	return BACKDROPS[id] ~= nil
end

--------------------------------------------------------------------------------------------------------------
-- Ornaments: 16-bit crowns resting on the wanted pets' trims, and the Capybara's tangerine. w x h art pixels,
-- drawn from the top-left; the bottom row sinks CROWN_SEAT px into the card.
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
			tipsA.Visible, tipsB.Visible = first, not first
		end)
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
			scale.Scale = 0.9 + 0.16 * v
			glow.BackgroundTransparency = 0.4 + 0.4 * (1 - v)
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
		local tinted = b.rays(8.5, 4, 3, 12, 1, "#F9A8D4", 0.45, 16)
		tinted.Rotation = 30
		b.anim(function(t)
			tinted.Rotation = 30 + t * 16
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
	end,
}

-- The starter's tangerine with its leaf: the same fruit the Capybara carries on its head, outlined in 16-bit.
CROWNS.Capybara = {
	w = 10,
	h = 9,
	gentle = true,
	draw = function(b)
		b.sprite(0, 0, {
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

-- A golden star-lure sparkling on the end of the fishing line.
ACCENTS.MoonFisher = function(b, art, layer, always)
	local lure = art:FindFirstChild("Lure", true) :: GuiObject?
	local halo = b.glow(0, 0, 2, "#FFE866", 0.55)
	local star = b.twinkle(0, 0, "#FFE866", 2, 4, 0)
	table.insert(always, function()
		if lure and lure.AbsoluteSize.X > 0 then
			local at = lure.AbsolutePosition + lure.AbsoluteSize / 2 - layer.AbsolutePosition
			star.Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y))
			halo.Position = UDim2.fromOffset(math.round(at.X) - 2 * P, math.round(at.Y) - 2 * P)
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
	local gradients: { UIGradient } = {}
	local anims: { Anim } = {}
	local always: { Anim } = {}

	-- The backdrop behind the portrait: a rich scene for the wanted pets, a calm gradient for the others.
	local backdrop = box(card, 0, TOP / P, W, H)
	backdrop.Name = "Backdrop"
	backdrop.ClipsDescendants = true
	backdrop.ZIndex = 2
	local scene = painter(backdrop, anims)
	local draw = BACKDROPS[id]
	if draw then
		draw(scene)
	else
		fallback(scene, tint)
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

	-- The rim: a 1 px tint of the tier colour (a full 2 px on the wanted pets) that brightens smoothly when the
	-- card is hovered, and thickens and lightens when it is selected.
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
			Transparency = if wanted or selected then 0 elseif hovered then RIM_HOVER else RIM_REST,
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
		l.ringStroke.Transparency = if wanted then 0.1 else 0.5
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

	-- One clock for the backdrop, accents and ornament. Reduce Motion keeps the first frame still; the lure
	-- tracker and the light levels keep running.
	local t, drawn, seen = 0, false, os.clock()
	Preview.animate(backdrop, owner, function(dt: number)
		if not (Screen.reduceMotion and drawn) then
			drawn = true
			t += dt
			for _, step in anims do
				step(t)
			end
			if kind == "prism" then
				glow.BackgroundColor3 = prismAt(t / 9)
			end
		end
		for _, step in always do
			step(t)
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
		glow.BackgroundTransparency = GLOW_REST + (GLOW_LIT - GLOW_REST) * glowLevel
		if gentle and crownScale then
			crownScale.Scale = if Screen.reduceMotion then 1 else 1 + 0.06 * glowLevel * wave(t, 3.4, 0)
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
