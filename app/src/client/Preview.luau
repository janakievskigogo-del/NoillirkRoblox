--!strict
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local buildMascot = require(script.Parent.Mascots)
local buildBalloons = require(script.Parent.Balloons)
local EmoteArt = require(script.Parent.EmoteArt)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)
local Art = require(script.Parent.World.Art)
local Ui = require(script.Parent.Ui)
-- The equipped mascot performs emote previews; Shop keeps this in sync with the profile.
-- PetTile: the rows of a 92x96 pet card (CardArt dresses it). The backdrop runs from the 4 px tier line to
-- the nameplate at plateTop; the portrait's art box sits centred in it, and the name centred in the plate.
local Preview = {
	emoteMascot = "Capybara",
	PetTile = { top = 11, height = 58, plateTop = 76, nameTop = 78 },
}
-- Emote cards keep their price line, so their art box stays above it.
local EMOTE_TILE = { top = 17, height = 45 }
type Entry = { owner: GuiObject, root: Frame, scroll: ScrollingFrame?, tick: (number) -> () }
local entries: { [Frame]: Entry } = {}
-- Built tile portraits by pet, emote and tile width, kept unparented for Preview.addMascotTile to clone.
local tileTemplates: { [string]: Frame } = {}
local CARD_SWAY = 4
local CARD_SWEEP = math.sin(math.rad(CARD_SWAY))
local CARD_FILL = 0.85
local CARD_MARGIN = 2

-- Measure the posed pixels in model space before the card applies its own scale.
-- Showcase bounds include space for flight effects and leave long idle wings undersized.
local function idleArtBounds(model: Frame): Rect
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	local function visit(frame: Frame, origin: Vector2, parentSize: Vector2, xAxis: Vector2, yAxis: Vector2)
		if not frame.Visible then
			return
		end
		local position, size = frame.Position, frame.Size
		local offset = Vector2.new(position.X.Offset, position.Y.Offset)
			+ parentSize * Vector2.new(position.X.Scale, position.Y.Scale)
		local dimensions = Vector2.new(size.X.Offset, size.Y.Offset)
			+ parentSize * Vector2.new(size.X.Scale, size.Y.Scale)
		local zoom = frame:FindFirstChildOfClass("UIScale")
		local scale = if zoom then zoom.Scale else 1
		local angle = math.rad(frame.Rotation)
		local cos, sin = math.cos(angle), math.sin(angle)
		local x = (xAxis * cos + yAxis * sin) * scale
		local y = (yAxis * cos - xAxis * sin) * scale
		local pivot = offset + dimensions * (Vector2.new(0.5, 0.5) - frame.AnchorPoint) * scale
		local center = origin + xAxis * pivot.X + yAxis * pivot.Y
		if frame.BackgroundTransparency < 1 then
			local halfX = (math.abs(x.X) * dimensions.X + math.abs(y.X) * dimensions.Y) / 2
			local halfY = (math.abs(x.Y) * dimensions.X + math.abs(y.Y) * dimensions.Y) / 2
			left, right = math.min(left, center.X - halfX), math.max(right, center.X + halfX)
			top, bottom = math.min(top, center.Y - halfY), math.max(bottom, center.Y + halfY)
		end
		local corner = center - (x * dimensions.X + y * dimensions.Y) / 2
		for _, child in frame:GetChildren() do
			if child:IsA("Frame") then
				visit(child, corner, dimensions, x, y)
			end
		end
	end
	visit(model, Vector2.zero, Vector2.one, Vector2.new(1, 0), Vector2.new(0, 1))
	return Rect.new(left, top, right, bottom)
end

local function fitMascotTile(bounds: Rect, size: Vector2): (number, Vector2)
	local available = size - Vector2.one * (2 * CARD_MARGIN)
	local sweptWidth = bounds.Width + bounds.Height * CARD_SWEEP
	local sweptHeight = bounds.Height + bounds.Width * CARD_SWEEP
	local scale = math.min(available.X / sweptWidth, available.Y / sweptHeight) * CARD_FILL
	return scale, (bounds.Min + bounds.Max) * (scale / 2)
end

local icons: { [string]: { string } } = {
	ExtraBalloon = { ".ggg.", "ggggg", "ggggg", ".ggg.", "..g..", "..w..", "...w." },
	DoubleCoins = { ".ggg..", "ggwgg.", "ggwggg", ".ggggg", "..ggg." },
	ReInflateRevive = { "..m..", ".mmm.", "mmmmm", "..m..", "..m..", ".www.", "wwwww" },
	HintPeek = { "..www..", ".wwgww.", "wwgkgww", ".wwgww.", "..www.." },
	SkipPrompt = { "g...g", "gg..g", "ggg.g", "ggggg", "ggg.g", "gg..g", "g...g" },
}
local function icon(parent: Frame, id: string)
	local colors =
		{ g = Theme.Gold, w = Theme.InkOnDark, m = Theme.Mint, k = Theme.Ink } :: { [string]: Color3 }
	for y, line in icons[id] do
		for x = 1, #line do
			local color = colors[line:sub(x, x)]
			if color then
				Art.box(parent, (x - 4) * 4, (y - 4) * 4, 4, 4, color)
			end
		end
	end
end
local function register(root: Frame, owner: GuiObject, tick: (number) -> ())
	local scroll = root:FindFirstAncestorWhichIsA("ScrollingFrame") :: ScrollingFrame?
	entries[root] = { owner = owner, root = root, scroll = scroll, tick = tick }
	root.Destroying:Once(function()
		entries[root] = nil
	end)
	tick(0)
end

function Preview.add(parent: Instance, owner: GuiObject, kind: string, id: string, position: UDim2)
	local root = Screen.frame(parent, { Size = UDim2.fromOffset(1, 1), Position = position })
	local content = Screen.frame(root, { Size = UDim2.fromOffset(1, 1) })
	local tickFrame: (number) -> ()
	local t = 0
	if kind == "Emote" then
		local emote = Emotes.get(id)
		local built, model, animate = "", nil :: Frame?, nil :: any
		Ui.make("UIScale", { Scale = 0.7, Parent = content })
		tickFrame = function(dt)
			t += dt
			if built ~= Preview.emoteMascot then
				if model then
					model:Destroy()
				end
				built = Preview.emoteMascot
				model, animate = buildMascot(content, built)
			end
			-- Loop: perform, then rest briefly.
			local cycle = t % (emote.duration + 0.8)
			local dx, dy, rotation = Emotes.pose(emote.motion, cycle, emote.duration)
			content.Position = UDim2.fromOffset(dx, dy)
			content.Rotation = rotation
			animate(dt, if cycle < emote.duration then "cheer" else "idle")
		end
	elseif kind == "Mascot" then
		local _, animate = buildMascot(content, id)
		Ui.make("UIScale", { Scale = 0.8, Parent = content })
		tickFrame = function(dt)
			t += dt
			animate(dt, "idle")
			content.Rotation = math.sin(t * 1.6) * CARD_SWAY
		end
	elseif kind == "Skin" then
		Ui.make("UIScale", { Scale = 0.45, Parent = content })
		content.Position = UDim2.fromOffset(0, 20)
		local bundle = buildBalloons(content)
		bundle.skin(id)
		tickFrame = function(dt)
			t += dt
			bundle.update(t, 3, 0, false, 0)
		end
	else
		if kind == "Theme" then
			local palette = Theme.CardThemes[id]
			local panel = Art.box(content, -23, -15, 46, 30, Theme.PromptFill:Lerp(palette.card, 0.12))
			Ui.stroke(palette.panel, 1).Parent = panel
			Art.box(panel, 4, 4, 13, 3, Theme.Gold)
			Art.box(panel, 4, 11, 35, 3, Theme.InkOnDark)
			Art.box(panel, 4, 16, 21, 3, Theme.InkOnDark)
			Art.box(panel, 4, 23, 25, 2, palette.panel)
		else
			icon(content, id)
		end
		tickFrame = function(dt)
			t += dt
			content.Position = UDim2.fromOffset(0, math.sin(t * 2) * 2)
			content.Rotation = math.sin(t) * 4
		end
	end
	register(root, owner, tickFrame)
end

local function tileKey(id: string, emoteId: string?, width: number): string
	return `{id}|{emoteId or ""}|{width}`
end

-- The posed, fitted portrait of a tile, built into `parent`.
local function buildTile(parent: Instance, id: string, emoteId: string?, width: number, height: number): Frame
	local content = Screen.frame(parent, { Size = UDim2.fromOffset(1, 1) })
	local _, animate = buildMascot(content, id)
	animate(0, "idle")
	if emoteId then
		EmoteArt.draw(content, emoteId)(0.3)
	end
	local scale, center = fitMascotTile(idleArtBounds(content), Vector2.new(width, height))
	content.Position = UDim2.fromOffset(0.5 - center.X, 0.5 - center.Y)
	Ui.make("UIScale", { Scale = scale, Parent = content })
	return content
end

-- Builds a pet card's portrait ahead of time, off screen and outside the game, so the first shelf to show
-- it only clones it. Returns false when it was already built.
function Preview.warmTile(id: string, width: number): boolean
	local key = tileKey(id, nil, width)
	if tileTemplates[key] then
		return false
	end
	local content = buildTile(Instance.new("Frame"), id, nil, width, Preview.PetTile.height)
	content.Parent = nil
	tileTemplates[key] = content
	return true
end

function Preview.addMascotTile(card: GuiObject, owner: GuiObject, id: string, emoteId: string?): Frame
	local box = if emoteId then EMOTE_TILE else Preview.PetTile
	local top, height = box.top, box.height
	local width = card.Size.X.Offset
	local viewport = Screen.frame(card, {
		Name = "MascotIcon",
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 0, height),
		ClipsDescendants = true,
		Active = false,
		Interactable = false,
	})
	local root = Screen.frame(viewport, {
		Size = UDim2.fromOffset(1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
	})
	-- A tile's portrait is a still pose (only the root sways), so the first one built for a pet is kept and
	-- later tiles clone it: a clone costs a few milliseconds where building the richest pets takes up to 35.
	local template = tileTemplates[tileKey(id, emoteId, width)]
	if template then
		template:Clone().Parent = root
	else
		tileTemplates[tileKey(id, emoteId, width)] = buildTile(root, id, emoteId, width, height):Clone()
	end
	if not emoteId then
		-- Keep the idle silhouette readable while the centered card portrait sways. The tilt moves in 0.2 degree
		-- steps and is written only when it steps: the portrait is hundreds of pixel frames, and a new angle every
		-- frame redraws them all, which a shelf of cards pays for heavily while it scrolls. (Rounded with floor,
		-- since math.round leaves a negative zero on small negative tilts that the comparison below misses.)
		local t, tilt = 0, 0
		register(root, owner, function(dt)
			t += dt
			local angle = if Screen.reduceMotion
				then 0
				else math.floor(math.sin(t * 1.6) * CARD_SWAY * 5 + 0.5) / 5
			if angle ~= tilt then
				tilt = angle
				root.Rotation = angle
			end
		end)
	end
	return viewport
end

-- Runs `tick` every frame while `owner` is visible and `root` is on screen in its shelf (tick(0) runs once
-- straight away).
function Preview.animate(root: Frame, owner: GuiObject, tick: (number) -> ())
	register(root, owner, tick)
end

function Preview.update(dt: number)
	for _, entry in entries do
		if entry.owner.Visible then
			local scroll = entry.scroll
			local at = entry.root.AbsolutePosition
			if
				not scroll
				or (
					at.Y + 30 >= scroll.AbsolutePosition.Y
					and at.Y - 30 <= scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y
					and at.X + 40 >= scroll.AbsolutePosition.X
					and at.X - 40 <= scroll.AbsolutePosition.X + scroll.AbsoluteSize.X
				)
			then
				entry.tick(dt)
			end
		end
	end
end
return Preview
