--!strict
-- Noillirk shop: a full-screen view over the live scenery. Top bar (BACK, title, Feathers), a centre stage
-- that shows the selected item (mascots with an IDLE | CLIMB showcase, balloons with POP too, emotes performed by
-- your mascot, on another pet when they are meant for one), a right-hand detail panel, and a bottom shelf of filter tabs and item cards.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Perks = require(Shared.Perks)
local Config = require(Shared.Config)
local PrimeClimb = require(Shared.PrimeClimb)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)
local Banner = require(script.Parent.Banner)
local CardArt = require(script.Parent.CardArt)
local EmoteArt = require(script.Parent.EmoteArt)
local EmotePen = require(script.Parent.EmotePen)
local Emotes = require(script.Parent.Emotes)
local BalloonArt = require(script.Parent.BalloonArt)
local Mascot = require(script.Parent.Mascot)
local MascotSpectacle = require(script.Parent.MascotSpectacle)
local Preview = require(script.Parent.Preview)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local SkyTakeover = require(script.Parent.SkyTakeover)
local Ui = require(script.Parent.Ui)
local Toolbar = require(script.Parent.Screens.Toolbar)
local redeem = (Remotes.Product.Parent :: Folder):WaitForChild("Redeem") :: RemoteEvent

local Shop = {}

-- Mascots whose CLIMB button plays one full gameplay ascent instead of the looping showcase. The Shop
-- clears its chrome into a full-width stage, holds the centred lobby pose for a beat, runs Noillirk Prime's
-- top-answer cloud climb with new clouds each time, then settles back into the idle pose and restores the
-- normal Shop layout.
local ASCENT_PREVIEW: { [string]: boolean } = { NoillirkPrime = true }
local ASCENT_DELAY = 0.5
local PREVIEW_TRIPS = 2
local PREVIEW_LEVEL = 4
-- Matches the round's Reduce Motion beat: a short static climb pose.
local STILL_SECONDS = 1.5
local POP_REST = 1 -- the pause between a pop on the stage and the balloons being back
local EMOTE_REST = 1.2 -- and the one before an emote starts again
local CLICK_REST = 0.18 -- the click of a card is over before the emote it starts
-- What the props of an emote take above and beside a pet, at the pet's own scale.
local EMOTE_ABOVE, EMOTE_BESIDE, EMOTE_BETWEEN = 78, 34, 44

-- The card shelf: the filter tabs, then the card strip, whose top pad leaves room for the crowns on the
-- wanted pets' cards (CardArt.CROWN_ROOM). The strip's 4 px scroll bar sits under the cards.
local STRIP_TOP = 56
local CARD_HEIGHT = 96
local STRIP_HEIGHT = CardArt.CROWN_ROOM + CARD_HEIGHT + 2 + 4
local SCROLL_EASE = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Same easing as the round's flight alpha.
local function flightAlpha(age: number, duration: number): number
	return math.clamp(math.min(age / 0.18, (duration - age) / 0.38), 0, 1)
end

type Item = {
	kind: string,
	id: string,
	name: string,
	price: number,
	rarity: string?,
	blurb: string,
	short: string?, -- the name on the card, where the full one is too long for small phones
	def: any,
}
-- A card on the shelf; pet cards carry CardArt's decoration.
type ShelfCard = { frame: TextButton, price: TextLabel?, item: Item, decoration: CardArt.Decoration? }

local BOOSTS = {
	{
		id = "ExtraBalloon",
		name = "Extra Balloon",
		blurb = "Ranked: a reserve balloon saves your last one, once per climb.",
		pass = true,
	},
	{ id = "DoubleCoins", name = "2x Feathers", blurb = "Double every Feather you earn.", pass = true },
	{
		id = "ReInflateRevive",
		name = "Re-Inflate",
		blurb = "Get back in the air once after you fall.",
		pass = false,
	},
	{ id = "HintPeek", name = "Hint Peek", blurb = "See the top 5 answers for one round.", pass = false },
	{
		id = "SkipPrompt",
		name = "Skip Prompt",
		blurb = "Skip a prompt without losing a balloon.",
		pass = false,
	},
}
local FILTERS = { "ALL", "EMOTES", "OWNED", "BALLOONS", "BOOSTS" }
local SECTION_TO_FILTER = { Mascots = "ALL", Emotes = "EMOTES", Skins = "BALLOONS", Boosts = "BOOSTS" }
local OWNERSHIP_KEYS: { [string]: string } =
	{ Mascot = "ownedMascots", Emote = "ownedEmotes", Skin = "ownedSkins" }
local PRISMATIC_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FACC15")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#EC4899")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#38BDF8")),
})
-- The reward callout under SHOP: white and gold pixel type with a dark outline.
local FEATHER_RATE = "1m CLIMBED = +1 FEATHER"
local FEATHER_RATE_RICH = `<font color="#FFFDF7">1m CLIMBED =</font> <font color="#FACC15">+1 FEATHER</font>`
local CALLOUT_OUTLINE = Color3.fromHex("#0B1220")
-- What the detail panel's tag says for items without a rarity, by kind (Skin matches the BALLOONS tab).
local KIND_TAGS: { [string]: string } = { Skin = "BALLOON", Boost = "BOOST" }

-- Emote definitions by id, so a quick-bar slot can colour its rarity accent line.
local emoteById: { [string]: any } = {}
for _, def in Config.Emotes do
	emoteById[def.id] = def
end

local holder: Frame
local profile: { [string]: any }? = nil
local round: { roomId: number, promptId: string }? = nil
local filter = "ALL"
local selected: Item? = nil
local asked: { kind: string, id: string, at: number }? = nil
local hideBehind: (boolean) -> () = function(_hidden: boolean) end
local refreshAll: () -> () = function() end

local function owned(kind: string, id: string): boolean
	if not profile then
		return false
	end
	local key = OWNERSHIP_KEYS[kind]
	return key ~= nil and table.find(profile[key] or {}, id) ~= nil
end

local function ownershipChanged(previous: { [string]: any }?, current: { [string]: any }): boolean
	if not previous then
		return true
	end
	for _, key in OWNERSHIP_KEYS do
		local before: { string } = previous[key] or {}
		local after: { string } = current[key] or {}
		if #before ~= #after then
			return true
		end
		for _, id in before do
			if not table.find(after, id) then
				return true
			end
		end
	end
	return false
end

local function itemsFor(name: string): { Item }
	local items: { Item } = {}
	local function add(kind: string, list: { any }, ownedOnly: boolean?)
		local entries: { { id: string } } = list
		for _, def in entries do
			if ownedOnly and not owned(kind, def.id) then
				continue
			end
			local data = def :: any
			table.insert(items, {
				kind = kind,
				id = def.id,
				name = data.name or data.text or def.id,
				price = data.price or 0,
				rarity = data.rarity,
				blurb = data.blurb or "",
				short = data.short,
				def = def,
			})
		end
	end
	if name == "ALL" then
		add("Mascot", Config.Mascots)
	elseif name == "EMOTES" then
		add("Emote", Config.Emotes)
	elseif name == "BALLOONS" then
		add("Skin", Config.Skins)
	elseif name == "BOOSTS" then
		add("Boost", BOOSTS)
	else
		add("Mascot", Config.Mascots, true)
		add("Emote", Config.Emotes, true)
		add("Skin", Config.Skins, true)
	end
	return items
end

-- Primary action for an item: label, enabled, and what pressing it does.
local function action(item: Item): (string, boolean, () -> ())
	local none = function() end
	if not profile then
		return "...", false, none
	end
	local p = profile :: { [string]: any }
	if item.kind == "Boost" then
		local tokens = (p.tokens or {})[item.id] or 0
		if (p.passes or {})[item.id] then
			return "OWNED", false, none
		end
		if round and tokens > 0 and item.id ~= "ReInflateRevive" then
			local context = round :: { roomId: number, promptId: string }
			return `USE ({tokens})`,
				true,
				function()
					redeem:FireServer(item.id, context.roomId, context.promptId)
				end
		end
		return if tokens > 0 then `GET MORE ({tokens})` else "GET",
			true,
			function()
				Remotes.Product:FireServer(item.id)
			end
	end
	if item.kind == "Emote" then
		if owned("Emote", item.id) then
			local bar = p.emoteBar or {}
			if table.find(bar, item.id) then
				return "TAKE OFF BAR",
					true,
					function()
						Remotes.Equip:FireServer("Emote", item.id)
					end
			end
			if #bar >= Config.EmoteBarSize then
				return "BAR FULL", false, none
			end
			return "ADD TO BAR", true, function()
				Remotes.Equip:FireServer("Emote", item.id)
			end
		end
		return `BUY · {Screen.format(item.price)} FEATHERS`,
			true,
			function()
				Remotes.Buy:FireServer("Emote", item.id)
			end
	end
	local equippedKey = if item.kind == "Mascot" then "equippedMascot" else "equippedSkin"
	if p[equippedKey] == item.id then
		return "WEARING", false, none
	end
	if owned(item.kind, item.id) then
		return "EQUIP", true, function()
			Remotes.Equip:FireServer(item.kind, item.id)
		end
	end
	if item.def.vip then
		if p.pendingMascot then
			return "PENDING...", false, none
		end
		return "GET WITH ROBUX", true, function()
			Remotes.Product:FireServer(item.id)
		end
	end
	if item.def.forSale == false then
		return "UNAVAILABLE", false, none
	end
	return `BUY · {Screen.format(item.price)} FEATHERS`,
		true,
		function()
			Remotes.Buy:FireServer(item.kind, item.id)
		end
end

local function accentBar(parent: GuiObject, zIndex: number): Frame
	return Screen.frame(parent, {
		Name = "TierAccent",
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Active = false,
		Interactable = false,
		ZIndex = zIndex,
	})
end

-- Largest text size from `largest` down to `smallest` that keeps `text` on one line within `width`.
local function fittedSize(
	text: string,
	font: Enum.Font,
	largest: number,
	smallest: number,
	width: number
): number
	local size = largest
	while
		size > smallest and TextService:GetTextSize(text, size, font, Vector2.new(10000, 10000)).X > width
	do
		size -= 1
	end
	return size
end

-- A detail-panel text line at a fixed size: it wraps inside the panel and grows to fit its text, so the
-- column below it moves down instead of the text shrinking or clipping.
local function panelText(parent: Instance, order: number, props: { [string]: any }): TextLabel
	local values: { [string]: any } = {
		Parent = parent,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Theme.BodyBold,
		TextColor3 = Theme.InkOnDark,
		TextScaled = false,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}
	for key, value in props do
		values[key] = value
	end
	return Ui.text(values)
end

-- A vertical run of detail-panel rows that sizes itself to its content.
local function panelGroup(parent: Instance, name: string, order: number, gap: number): Frame
	local frame = Screen.frame(parent, {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	local list = Ui.list(Enum.FillDirection.Vertical, gap, Enum.HorizontalAlignment.Left) :: UIListLayout
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	list.Parent = frame
	return frame
end

function Shop.build(parent: Frame, onClose: () -> (), hide: ((boolean) -> ())?)
	hideBehind = hide or hideBehind
	holder = Screen.frame(parent, {
		Name = "Shop",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		Visible = false,
		ZIndex = 50,
	})
	local hudZ = 3

	-- Top bar.
	local back = Screen.button(holder, if Screen.skin then "BACK" else "◄ BACK", function()
		Shop.close()
		onClose()
	end, {
		Name = "Back",
		Size = UDim2.fromOffset(104, 44),
		BackgroundColor3 = Theme.LobbyNavy,
		ZIndex = hudZ,
		Cue = "ui_back_close",
	})
	if Screen.skin then
		Toolbar.mark(back, "back")
	end
	-- The shop's name on a sign hanging from the top of the screen (on phones it is just the title).
	local nameSign = Screen.frame(holder, {
		Name = "NameSign",
		AnchorPoint = Vector2.new(0.5, 0),
		Visible = false,
		ZIndex = hudZ - 1,
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.LobbyNavy,
	})
	Screen.dress(nameSign, "plate", { deco = 3, seed = 2 })
	Screen.hang(nameSign, 44)
	local signed = false
	local title = Screen.label(holder, "SHOP", {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(300, 34),
		Font = Theme.Title,
		TextColor3 = if Screen.skin then Color3.fromHex("#FF8FB0") else Color3.new(1, 1, 1),
		MaxTextSize = 30,
		ZIndex = hudZ,
	})
	title.TextStrokeTransparency = 0.4
	-- One line, sized in layout() to the room between BACK and the Feathers pill (or the full width on
	-- narrow screens, where it drops under that row).
	local subtitle = Ui.text({
		Name = "FeatherRate",
		Parent = holder,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(300, 20),
		Font = Theme.Title,
		RichText = true,
		Text = FEATHER_RATE_RICH,
		TextColor3 = Color3.fromHex("#FFFDF7"),
		TextScaled = false,
		TextWrapped = false,
		TextSize = 16,
		ZIndex = hudZ,
	})
	Ui.make("UIStroke", {
		Color = CALLOUT_OUTLINE,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Parent = subtitle,
	})
	local pill = Screen.panel(
		holder,
		{ AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Theme.LobbyNavy, ZIndex = hudZ },
		Theme.LobbyCyan
	)
	Toolbar.symbol(pill, "Feather", Theme.Gold, UDim2.new(0, 18, 0.5, 0))
	local balance = Screen.label(pill, "", {
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -40, 1, 0),
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(255, 243, 220),
		MaxTextSize = 24,
	})

	Screen.singleLine(balance)

	-- Centre stage.
	local stage = Screen.frame(holder, { Name = "Stage", ClipsDescendants = true, ZIndex = 2 })
	local backdrop = Screen.backdrop(holder, Theme.PanelDeep, 1)
	local sky = SkyTakeover.create(backdrop, 1, stage)
	local spectacle = Screen.frame(stage, { Name = "Spectacle", Size = UDim2.fromScale(1, 1) })
	local showcase = Screen.frame(stage, { Name = "Showcase", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local controls = Screen.frame(stage, { Name = "Controls", AnchorPoint = Vector2.new(0.5, 1), ZIndex = 3 })
	local idleButton = Screen.button(controls, "IDLE", function() end, {})
	local climbButton = Screen.button(controls, "CLIMB", function() end, { Cue = "none" }) -- the pet's voice
	local popButton = Screen.button(controls, "POP", function() end, { Cue = "none" }) -- the balloon's own pop
	local playButton = Screen.button(
		controls,
		"PREVIEW: PLAY",
		function() end,
		{ Size = UDim2.fromScale(1, 1) }
	)

	-- Right panel: a top-down column of rows at fixed text sizes picked from the panel's width
	-- (fitPanel), each wrapping to its own height; rows with nothing to say collapse out of the column.
	local panel = Screen.panel(
		holder,
		{ Name = "Details", BackgroundColor3 = Theme.LobbyNavy, ZIndex = hudZ },
		Theme.LobbyCyan
	)
	local panelScroll = Screen.scroll(panel, UDim2.fromScale(1, 1))
	local panelAccent = accentBar(panel, 2)
	if Screen.skin then
		panelAccent.Size, panelAccent.Position = UDim2.new(1, -28, 0, 4), UDim2.fromOffset(14, 7)
	end
	local panelGradient = Instance.new("UIGradient")
	panelGradient.Color = PRISMATIC_COLORS
	panelGradient.Enabled = false
	panelGradient.Parent = panelAccent
	local detailsList = Screen.stack(panelScroll, 14, 14)
	local panelPadding = panelScroll:FindFirstChildOfClass("UIPadding") :: UIPadding

	-- Rarity pill and name.
	local header = panelGroup(panelScroll, "Header", 1, 6)
	local rarityPill = Screen.frame(header, {
		Name = "RarityPill",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.82,
	})
	Ui.corner(11).Parent = rarityPill
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), Parent = rarityPill })
	local rarityLabel = Ui.text({
		Name = "Rarity",
		Parent = rarityPill,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		Font = Theme.Mono,
		TextScaled = false,
		TextWrapped = false,
		TextSize = 12,
	})
	local nameLabel =
		panelText(header, 2, { Name = "ItemName", Font = Theme.Title, TextColor3 = Color3.new(1, 1, 1) })
	-- Item description: emotes and boosts only (a mascot's perk below says what it does).
	local blurbLabel = panelText(panelScroll, 2, { Name = "Blurb", TextColor3 = Theme.MutedOnDark })
	-- The tier perk: its name, then what it does.
	local perkGroup = panelGroup(panelScroll, "PerkInfo", 3, 4)
	local perkTitle = panelText(perkGroup, 1, { Name = "PerkTitle", TextColor3 = Theme.Gold })
	local perkLabel = panelText(perkGroup, 2, { Name = "Perk" })
	-- Equip / buy, and how many Feathers are still missing.
	local actionGroup = panelGroup(panelScroll, "ActionRow", 4, 6)
	local actionButton = Screen.button(actionGroup, "", function() end, {
		Name = "Action",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 46),
		Font = Theme.Title,
		Cue = "none", -- see its Activated
	})
	local actionPad = 10
	Ui.make(
		"UIPadding",
		{ PaddingLeft = UDim.new(0, actionPad), PaddingRight = UDim.new(0, actionPad), Parent = actionButton }
	)
	-- One line at a fitted size (fitAction), so a long BUY label shrinks on phones instead of wrapping.
	actionButton.TextScaled = false
	actionButton.TextWrapped = false
	local need = panelText(actionGroup, 2, { Name = "Need", Font = Theme.Mono, TextColor3 = Theme.Coral })
	-- IN A ROOM nameplate (mascots) or the emote quick bar.
	local extraGroup = panelGroup(panelScroll, "ExtraInfo", 5, 6)
	local extraTitle =
		panelText(extraGroup, 1, { Name = "ExtraTitle", Font = Theme.Mono, TextColor3 = Theme.LobbyCyan })
	local extra = Screen.frame(extraGroup, { Name = "Extra", LayoutOrder = 2, Size = UDim2.fromScale(1, 0) })

	local nameSizes = { largest = 24, smallest = 16 }
	local contentWidth = 200
	local function fitName()
		nameLabel.TextSize = fittedSize(
			nameLabel.Text,
			Theme.Title,
			nameSizes.largest,
			nameSizes.smallest,
			contentWidth + nameLabel.Size.X.Offset
		)
	end
	local function fitAction()
		actionButton.TextSize =
			fittedSize(actionButton.Text, Theme.Title, 16, 11, contentWidth - 2 * actionPad)
	end
	-- Text sizes and padding for the panel's width (200-320 px): roomy on desktop, one step down on phones.
	local headerLayout = assert(header:FindFirstChildOfClass("UIListLayout"))
	local perkLayout = assert(perkGroup:FindFirstChildOfClass("UIListLayout"))
	local extraLayout = assert(extraGroup:FindFirstChildOfClass("UIListLayout"))
	local roomScale = 1
	local inlineRoom = false
	local function fitRoom()
		local preview = extra:FindFirstChild("RoomPreview")
		local beside = inlineRoom and preview ~= nil
		extraLayout.FillDirection = if beside
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		extraTitle.Size = if beside then UDim2.fromOffset(72, 16) else UDim2.fromScale(1, 0)
		extraTitle.TextYAlignment = if beside then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top
		extraLayout.VerticalAlignment = if beside
			then Enum.VerticalAlignment.Center
			else Enum.VerticalAlignment.Top
		if preview and preview:IsA("Frame") then
			local scale = assert(preview:FindFirstChildOfClass("UIScale"))
			scale.Scale = roomScale
			preview.Size = UDim2.new(1 / roomScale, 0, 0, 48)
			extra.Size = UDim2.new(1, if beside then -78 else 0, 0, math.ceil(48 * roomScale) + 2)
		end
	end
	local function fitPanel(width: number, height: number)
		local density = math.clamp((height - 175) / 155, 0, 1)
		local compact = density < 0.8
		-- Inside the frame, where there is one.
		local pad = math.round(7 + density * 9) + (if Screen.skin then 3 else 0)
		inlineRoom = height < 198
		local tight = height < 170
		detailsList.Padding = UDim.new(0, if tight then 1 else math.round(3 + 11 * density))
		perkLayout.Padding = UDim.new(0, math.round(1 + 3 * density))
		extraLayout.Padding = UDim.new(0, math.round(1 + 5 * density))
		headerLayout.FillDirection = if compact
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		headerLayout.VerticalAlignment = if compact
			then Enum.VerticalAlignment.Center
			else Enum.VerticalAlignment.Top
		nameLabel.Size = UDim2.new(1, if compact then -110 else 0, 0, 0)
		roomScale = if tight then 0.56 else 0.7 + 0.3 * density
		fitRoom()
		panelPadding.PaddingLeft, panelPadding.PaddingRight = UDim.new(0, pad), UDim.new(0, pad)
		panelPadding.PaddingTop, panelPadding.PaddingBottom =
			UDim.new(0, if tight then 4 else pad + 2), UDim.new(0, if tight then 2 else pad)
		contentWidth = width - 2 * pad
		nameSizes.largest, nameSizes.smallest = math.round(16 + 8 * density), if compact then 12 else 16
		rarityLabel.TextSize = if compact then 11 else 12
		blurbLabel.TextSize = if compact then 13 else 15
		perkTitle.TextSize = if compact then 14 else 16
		perkLabel.TextSize = if height < 190 then 12 elseif compact then 13 else 15
		need.TextSize = if compact then 11 else 12
		extraTitle.TextSize = if compact then 11 else 12
		fitName()
		fitAction()
	end

	local shelf = Screen.panel(holder, {
		Name = "Shelf",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Theme.LobbyNavy,
		ZIndex = hudZ,
	}, Theme.PromptEdge)
	-- A market stall: the pet shelf under a striped awning.
	local awning = Screen.frame(shelf, { Name = "Awning", AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2 })
	Screen.dress(awning, "stall")
	local tabs = Screen.horizontal(shelf, UDim2.new(1, -12, 0, 52), UDim2.fromOffset(6, 2))
	local stripSlot = Screen.frame(shelf, { Name = "CardWindow" })
	local stripScale: UIScale = Ui.make("UIScale", { Parent = stripSlot })
	local strip = Ui.make("ScrollingFrame", {
		Name = "Strip",
		Parent = stripSlot,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Theme.LobbyCyan,
	}) :: ScrollingFrame
	local listLayout =
		Ui.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left) :: UIListLayout
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	listLayout.Parent = strip
	-- Edge padding so the first and last cards sit fully inside the window at either end, and room on top
	-- for the crowns. The canvas sizes itself to the card row (AutomaticCanvasSize).
	Ui.make("UIPadding", {
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
		PaddingTop = UDim.new(0, CardArt.CROWN_ROOM),
		Parent = strip,
	})
	-- The arrows and the mouse wheel glide the shelf; repeated presses add up from where the glide is heading.
	local scrollTween: Tween? = nil
	local scrollTarget = 0
	local function stopScroll()
		if scrollTween then
			scrollTween:Cancel()
			scrollTween = nil
		end
	end
	local function scrollBy(dx: number)
		local limit = math.max(0, strip.AbsoluteCanvasSize.X - strip.AbsoluteWindowSize.X)
		local from = if scrollTween then scrollTarget else strip.CanvasPosition.X
		scrollTarget = math.clamp(from + dx, 0, limit)
		stopScroll()
		if Screen.reduceMotion then
			strip.CanvasPosition = Vector2.new(scrollTarget, 0)
			return
		end
		local tween =
			TweenService:Create(strip, SCROLL_EASE, { CanvasPosition = Vector2.new(scrollTarget, 0) })
		tween.Completed:Once(function()
			if scrollTween == tween then
				scrollTween = nil
			end
		end)
		scrollTween = tween
		tween:Play()
	end
	local arrows: { [number]: TextButton } = {}
	for _, side in { -1, 1 } do
		arrows[side] = Screen.button(shelf, if side < 0 then "<" else ">", function()
			scrollBy(side * math.max(98, strip.AbsoluteWindowSize.X * 0.8))
		end, {
			Name = if side < 0 then "ScrollLeft" else "ScrollRight",
			Cue = "ui_shop_scroll",
			AnchorPoint = Vector2.new(if side < 0 then 0 else 1, 0.5),
			Position = UDim2.new(
				if side < 0 then 0 else 1,
				if side < 0 then 8 else -8,
				0,
				STRIP_TOP + CardArt.CROWN_ROOM + CARD_HEIGHT / 2
			),
			Size = UDim2.fromOffset(44, 88),
			BackgroundColor3 = Theme.SlateRaised,
			Font = Theme.Title,
		})
	end
	-- Mouse wheels only scroll vertically; turn them into horizontal shelf scrolling.
	strip.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			scrollBy(-input.Position.Z * 120)
		end
	end)

	-- Stage state.
	local stageMascot: typeof(Mascot.create(showcase))? = nil
	local stagePet = "" -- the pet on the stage: the picked one, or the wearer of the picked balloons
	local stageSky: string? = nil
	local stageMode: "idle" | "climb" | "pop" = "idle"
	-- POP takes one balloon a click. A click during a pop waits for it to end, and after a rest they all come back.
	local balloonsLeft, popAgain = 3, false
	local popEndsAt = -math.huge
	local stageClock = 0
	local nextStageLaunch = 0
	-- One-shot ascent preview (ASCENT_PREVIEW mascots): stage clock of ignition, and whether it fired.
	local ascentAt: number? = nil
	local ascentLaunched = false
	-- Stage mode for the ascent preview: the Shop chrome hides and the stage blends (0..1) to full width.
	local focused = false
	local focusBlend = 0
	local normalStageSize = Vector2.zero
	-- Pixels the stage top has moved up from its normal Shop position (stage mode reaches the screen top).
	local stageTopShift = 0
	local relayout: () -> () = function() end
	-- The buttons under the pet, in whole pixels: side by side, or on top of each other where the stage is too narrow
	-- for three (an upright phone).
	local controlWidth = 89
	local stackedRoom = 0 -- what a stack takes from the pet, above the usual single row
	local function placeControls()
		local row = if popButton.Visible
			then { idleButton, climbButton, popButton }
			else { idleButton, climbButton }
		local count = #row
		local width = math.min(controlWidth, math.floor((normalStageSize.X - 8 * count) / count))
		local stacked = count == 3 and width < 60
		if stacked then
			width = math.min(controlWidth, normalStageSize.X - 8)
		end
		width = math.max(1, width - width * count % 2) -- an odd row would be centred on half a pixel
		stackedRoom = if stacked then 2 * (44 + 8) else 0
		local across, down = if stacked then 0 else width + 8, if stacked then 44 + 8 else 0
		controls.Size = UDim2.fromOffset(width + across * (count - 1), 44 + down * (count - 1))
		for i, button in row do
			button.Position = UDim2.fromOffset((i - 1) * across, (i - 1) * down)
			button.Size = UDim2.fromOffset(width, 44)
		end
	end
	local function setFocus(on: boolean)
		if focused == on then
			return
		end
		focused = on
		-- The chrome (BACK and the IDLE | CLIMB toggle included) hides and returns at once; only the stage
		-- glides, out to the full screen so the backdrop and clouds run flush to the top edge.
		title.Visible, pill.Visible, panel.Visible, shelf.Visible =
			not on and title.Size.X.Offset >= 64, not on, not on, not on
		nameSign.Visible = signed and not on
		back.Visible, controls.Visible = not on, not on
		relayout()
	end
	local function hash(i: number, k: number): number
		return (math.sin(i * 12.9898 + k * 78.233) * 43758.5453) % 1
	end
	local streaks: { Frame } = {}
	for i = 1, 130 do
		local streak = Instance.new("Frame")
		streak.BorderSizePixel = 0
		streak.Visible = false
		streak.Parent = spectacle
		streaks[i] = streak
	end
	-- The emote on the stage: the player's own pet, the one it teases when it is meant for somebody, and the next start.
	type Act = { pet: any, target: any?, id: string, seconds: number, startsAt: number, loud: boolean }
	local act: Act? = nil

	-- Cuts a running ascent preview: no cue keeps ringing and no cloud stays on the stage.
	local function stopAscent()
		if ascentAt and stageMascot then
			stageMascot.cancelFlight()
		end
		ascentAt, ascentLaunched = nil, false
		setFocus(false)
	end

	local function clearStage()
		stopAscent()
		-- Closing the Shop (BACK) or switching items restores the normal layout at once.
		if focusBlend ~= 0 then
			focusBlend = 0
			relayout()
		end
		if stageMascot then
			stageMascot.destroy()
		end
		if act then
			act.pet.destroy()
			if act.target then
				act.target.destroy()
			end
			Sounds.hushEmote()
		end
		for _, child in showcase:GetChildren() do
			child:Destroy()
		end
		stageMascot, act = nil, nil
		stageSky = nil
		sky.reset()
		for _, s in streaks do
			s.Visible = false
		end
	end

	local modeButtons = { idle = idleButton, climb = climbButton, pop = popButton }
	local function paintToggle()
		for mode, button in modeButtons do
			Screen.buttonColors(
				button,
				if stageMode == mode then Theme.LobbyCyan else Theme.LobbyNavy,
				if stageMode == mode then Theme.LobbyNavy else Theme.InkOnDark
			)
		end
	end
	local function returnBalloons()
		popAgain = false
		if balloonsLeft < 3 and stageMascot then
			stageMascot.setCount(3, false, 0)
		end
		balloonsLeft = 3
	end
	local function popBalloon()
		if balloonsLeft == 0 then
			returnBalloons()
		end
		balloonsLeft -= 1
		popAgain = false
		popEndsAt = stageClock + BalloonArt.popSeconds(if selected then selected.id else "")
		if stageMascot then
			stageMascot.setCount(balloonsLeft, true, 0)
		end
	end

	-- heard: the player clicked it, so an emote starts right after the click and with its sound.
	local function showStage(item: Item, heard: boolean?)
		clearStage()
		stageClock, nextStageLaunch = 0, 0
		balloonsLeft, popAgain, popEndsAt = 3, false, -math.huge
		if stageMode == "pop" then
			stageMode = "idle"
		end
		idleButton.Visible = item.kind == "Mascot" or item.kind == "Skin"
		climbButton.Visible = idleButton.Visible
		popButton.Visible = item.kind == "Skin"
		placeControls()
		playButton.Visible = item.kind == "Emote"
		if item.kind == "Mascot" or item.kind == "Skin" then
			local balloons = if profile
				then profile.equippedSkin or Config.Skins[1].id
				else Config.Skins[1].id
			stagePet = item.id
			if item.kind == "Skin" then
				-- Balloons are shown on the player's own pet, or on the Capybara when that one flies without any.
				balloons = item.id
				local own = if profile then profile.equippedMascot else nil
				stagePet = if own and Catalog.mascot(own).flight == "balloon_assisted"
					then own
					else "Capybara"
			end
			local mascot = Mascot.create(showcase)
			mascot.colors(balloons, stagePet)
			stageMascot = mascot
			if item.kind == "Mascot" and SkyTakeover.supports(item.id) then
				stageSky = item.id
				sky.prepare(item.id)
			end
			local def = Catalog.mascot(stagePet)
			local trail = def.trail or { def.color }
			for i, s in streaks do
				s.BackgroundColor3 = if i % 3 == 0 then trail[1] else Color3.new(1, 1, 1)
			end
			paintToggle()
		elseif item.kind == "Emote" then
			local own = if profile then profile.equippedMascot or "Capybara" else "Capybara"
			-- The pet that is hit goes in first: whoever does the emote is in front.
			local target = nil
			if Emotes.hits(item.id) then
				-- Never the same pet twice.
				target = Mascot.create(showcase)
				target.colors(Config.Skins[1].id, if own == "Owl" then "PrismOwl" else "Owl")
			end
			local pet = Mascot.create(showcase)
			pet.colors(
				if profile then profile.equippedSkin or Config.Skins[1].id else Config.Skins[1].id,
				own
			)
			act = {
				pet = pet,
				target = target,
				id = item.id,
				seconds = Emotes.get(item.id).duration,
				startsAt = if heard then CLICK_REST else 0.35,
				loud = heard == true,
			}
		else
			local frame = Screen.frame(
				showcase,
				{ Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(1, 1) }
			)
			Ui.make("UIScale", { Scale = 2.6, Parent = frame })
			Preview.add(frame, holder, item.kind, item.id, UDim2.fromOffset(0, 0))
		end
	end

	idleButton.Activated:Connect(function()
		stopAscent()
		returnBalloons()
		stageMode = "idle"
		paintToggle()
	end)
	popButton.Activated:Connect(function()
		stopAscent()
		stageMode = "pop"
		if stageClock < popEndsAt then
			popAgain = true
		else
			popBalloon()
		end
		paintToggle()
	end)
	climbButton.Activated:Connect(function()
		stopAscent()
		returnBalloons()
		stageMode = "climb"
		nextStageLaunch = stageClock
		-- Noillirk Prime climbs in silence.
		if not selected or ASCENT_PREVIEW[selected.id] or not Sounds.voice(selected.id) then
			Sounds.play("ui_click")
		end
		if selected and ASCENT_PREVIEW[selected.id] then
			-- Clear the stage, hold the centred lobby pose for a beat, then run the full ascent once
			-- (clicking again replays it).
			setFocus(true)
			ascentAt = stageClock + ASCENT_DELAY
			if stageMascot then
				stageMascot.clouds(PREVIEW_TRIPS, tostring(math.random(1, 1e6)))
			end
		end
		paintToggle()
	end)
	playButton.Activated:Connect(function()
		if act then
			act.startsAt, act.loud = stageClock, true
		end
	end)

	-- Panel extras: nameplate preview for mascots, quick bar for emotes.
	local function showExtra(item: Item)
		for _, child in extra:GetChildren() do
			child:Destroy()
		end
		extra.Size = UDim2.fromScale(1, 0)
		extraTitle.Text = ""
		fitRoom()
		extraGroup.Visible = item.kind == "Mascot" or (item.kind == "Emote" and profile ~= nil)
		if item.kind == "Mascot" then
			extraTitle.Text = "IN A ROOM"
			extra.Size = UDim2.new(1, 0, 0, 52)
			local preview = Screen.frame(extra, { Name = "RoomPreview" })
			Ui.make("UIScale", { Parent = preview })
			Banner.create(
				preview,
				item.id,
				Players.LocalPlayer.DisplayName,
				{ Size = UDim2.new(1, 0, 0, 48) }
			)
			fitRoom()
		elseif item.kind == "Emote" and profile then
			local bar = profile.emoteBar or {}
			extraTitle.Text = `QUICK BAR · {#bar} OF {Config.EmoteBarSize}`
			extra.Size = UDim2.new(1, 0, 0, 70)
			for i = 1, Config.EmoteBarSize do
				local id = bar[i]
				local slot = Screen.button(extra, "", function()
					if id then
						for _, candidate in itemsFor("EMOTES") do
							if candidate.id == id then
								Shop.select(candidate, true)
							end
						end
					end
				end, {
					Position = UDim2.new((i - 1) / 4, 2, 0, 0),
					Size = UDim2.new(0.25, -4, 0, 66),
					BackgroundColor3 = if id == item.id then Theme.LobbyCyan else Theme.SlateRaised,
					Skin = false,
				})
				if id then
					-- Rarity accent line on each quick-bar slot, matching the emote cards.
					local rarity = emoteById[id] and emoteById[id].rarity
					local accent = accentBar(slot, 3)
					accent.BackgroundColor3 = if Catalog.prismatic(rarity)
						then Color3.new(1, 1, 1)
						else Catalog.color(rarity)
					local picture = EmoteArt.icon(id)
					if picture then
						EmotePen.still(slot, picture, 1.5)
					end
				end
			end
		end
	end

	local function refreshPanel()
		panelScroll.CanvasPosition = Vector2.zero
		local item = selected
		panel.Visible = item ~= nil
		if not item then
			Shop.currentAction = nil
			return
		end
		local label, enabled, run = action(item)
		local mascot = item.kind == "Mascot"
		local prismatic = Catalog.prismatic(item.rarity)
		-- Emotes get the rarity line too, so their tier matches the card shelf.
		local accentShown = mascot or (item.kind == "Emote" and item.rarity ~= nil)
		panelAccent.Visible = accentShown
		panelAccent.BackgroundColor3 = if prismatic then Color3.new(1, 1, 1) else Catalog.color(item.rarity)
		panelGradient.Enabled = accentShown and prismatic
		rarityLabel.Text = if item.rarity
			then Catalog.mark(item.rarity)
			else KIND_TAGS[item.kind] or string.upper(item.kind)
		local tint = if item.rarity then Catalog.color(item.rarity) else Theme.LobbyCyan
		rarityLabel.TextColor3, rarityPill.BackgroundColor3 = tint, tint
		nameLabel.Text = string.upper(item.name)
		fitName()
		blurbLabel.Text = if mascot then "" else item.blurb
		blurbLabel.Visible = blurbLabel.Text ~= ""
		local perk = if mascot then Perks.forTier(item.rarity) else nil
		perkGroup.Visible = perk ~= nil
		perkTitle.Text = if perk then perk.name else ""
		perkLabel.Text = if perk then perk.text else ""
		actionButton.Text = label
		fitAction()
		actionButton.Interactable = enabled
		Screen.buttonColors(
			actionButton,
			if enabled then Theme.LobbyCoral else Theme.SlateRaised,
			if enabled then Color3.new(1, 1, 1) else Theme.MutedOnDark
		)
		local short = if profile and label:sub(1, 3) == "BUY" then item.price - (profile.feathers or 0) else 0
		need.Text = if short > 0 then `{Screen.format(short)} more Feathers to go` else ""
		need.Visible = need.Text ~= ""
		showExtra(item)
		Shop.currentAction = run
	end
	actionButton.Activated:Connect(function()
		if not Shop.currentAction or not selected then
			return
		end
		-- What Feathers pay for, and what is put on, sounds once the server has agreed (Shop.refresh).
		if need.Visible then
			Sounds.play("ui_disabled")
		elseif actionButton.Text:find("ROBUX") or selected.kind == "Boost" then
			Sounds.play("ui_click")
		end
		asked = { kind = selected.kind, id = selected.id, at = os.clock() }
		Shop.currentAction()
	end)

	-- price: the status / price line under the name; pet cards have none (their panel shows it).
	local cards: { [string]: ShelfCard } = {}
	local shelfGradients: { UIGradient } = {}
	local function paintCard(card: ShelfCard)
		local price = card.price
		if price then
			local label = action(card.item)
			price.Text = if label:sub(1, 3) == "BUY" then Screen.format(card.item.price) else label
		end
		local isSelected = selected ~= nil and selected.kind == card.item.kind and selected.id == card.item.id
		local stroke = card.frame:FindFirstChildOfClass("UIStroke")
		if card.decoration then
			-- Pet cards paint their own tier rim, which brightens and thickens when selected.
			card.decoration.select(isSelected)
		elseif stroke then
			stroke.Color = if isSelected then Theme.LobbyCyan else Theme.PromptEdge
			stroke.Thickness = if isSelected then 3 else 1
		end
	end
	local function refreshCards()
		for _, card in cards do
			paintCard(card)
		end
	end

	function Shop.select(item: Item, heard: boolean?)
		selected = item
		showStage(item, heard)
		panelScroll.CanvasPosition = Vector2.zero
		refreshPanel()
		refreshCards()
	end

	-- A shelf is built across frames, never in one: each frame adds cards until BUILD_BUDGET is spent. The new
	-- cards are built hidden behind the shelf on show, which stays (no longer clickable) until a whole window
	-- of new cards is ready; then the two swap in one frame, so the strip never shows a gap or a half-built row.
	-- The rest of the row joins off screen; old cards are destroyed a few a frame once no build is running. Each
	-- build carries a token: switching tabs (or closing the Shop) mid-build drops it, and its hidden cards leave
	-- with the shelf.
	local BUILD_BUDGET = 0.006
	local buildToken = 0
	-- The token of the build in progress (0 when none); a dropped build no longer matches buildToken.
	local buildingToken = 0
	local doomed: { Instance } = {}
	local reaping = false
	local function retire(list: { GuiObject })
		local pressed = Screen.pressed
		for _, child in list do
			child.Visible = false
			if pressed and (pressed == child or pressed:IsDescendantOf(child)) then
				Screen.pressed = nil
			end
			table.insert(doomed, child)
		end
		if reaping then
			return
		end
		reaping = true
		task.spawn(function()
			while #doomed > 0 do
				task.wait()
				local started = os.clock()
				while
					buildingToken ~= buildToken
					and #doomed > 0
					and os.clock() - started < BUILD_BUDGET / 2
				do
					(table.remove(doomed) :: Instance):Destroy()
				end
			end
			reaping = false
		end)
	end
	local function onShelf(): { GuiObject }
		local list = {}
		for _, child in strip:GetChildren() do
			if child:IsA("GuiObject") and not table.find(doomed, child) then
				table.insert(list, child)
			end
		end
		return list
	end

	local tabButtons: { [string]: TextButton } = {}
	local function clearShelf()
		buildToken += 1
		retire(onShelf())
		cards = {}
		shelfGradients = {}
		stopScroll()
		strip.CanvasPosition = Vector2.zero
	end
	local function buildCard(i: number, item: Item, gradients: { UIGradient }): ShelfCard
		-- Pet cards are dressed by CardArt; their crowns rise above the card, so they don't clip.
		local pet = item.kind == "Mascot"
		local card = Screen.button(strip, "", function()
			Shop.select(item, true)
		end, {
			Name = item.id,
			LayoutOrder = i,
			Size = UDim2.fromOffset(92, CARD_HEIGHT),
			BackgroundColor3 = if pet then CardArt.PLATE else Theme.SlateRaised,
			Active = true,
			Selectable = true,
			AutoButtonColor = false,
			ClipsDescendants = not pet,
			ZIndex = 4,
			Cue = if pet and (item.rarity == "OVER THE MOON" or item.rarity == "TRUE NOILLIRK")
				and Sounds.available("bonus_spark") then "bonus_spark" else "ui_shop_select",
			Visible = false,
			Skin = false,
		})
		local art: Frame
		if pet then
			art = Preview.addMascotTile(card, holder, item.id)
		else
			art = Screen.frame(card, {
				Size = UDim2.fromScale(1, 1),
				Active = false,
				Interactable = false,
			})
			Preview.add(art, holder, item.kind, item.id, UDim2.fromOffset(46, 38))
		end
		for _, child in art:GetDescendants() do
			if child:IsA("GuiObject") then
				child.Active = false
				child.Interactable = false
			end
		end
		-- Pet cards carry only the portrait and the name (on CardArt's nameplate).
		local decoration = if pet then CardArt.decorate(card, holder, item.def, art) else nil
		if decoration then
			for _, gradient in decoration.gradients do
				table.insert(gradients, gradient)
			end
		else
			Screen.label(card, item.short or item.name, {
				Name = "ItemName",
				Position = UDim2.fromOffset(4, 62),
				Size = UDim2.new(1, -8, 0, 16),
				MaxTextSize = 12,
				Active = false,
				Interactable = false,
				ZIndex = 2,
			})
		end
		local price = if pet
			then nil
			else Screen.label(card, "", {
				Name = "Status",
				Position = UDim2.fromOffset(2, 78),
				Size = UDim2.new(1, -4, 0, 14),
				Font = Theme.Mono,
				TextColor3 = Theme.Gold,
				MaxTextSize = 11,
				Active = false,
				Interactable = false,
				ZIndex = 2,
			})
		if item.kind == "Emote" then
			-- Same rarity accent line the pet cards carry, so every emote tier reads at a glance.
			local bar = accentBar(card, 3)
			if Catalog.prismatic(item.rarity) then
				bar.BackgroundColor3 = Color3.new(1, 1, 1)
				local gradient = Instance.new("UIGradient")
				gradient.Color = PRISMATIC_COLORS
				gradient.Parent = bar
				table.insert(gradients, gradient)
			else
				bar.BackgroundColor3 = Catalog.color(item.rarity)
			end
		end
		return { frame = card, price = price, item = item, decoration = decoration }
	end
	local function renderShelf(preserveSelection: boolean?)
		buildToken += 1
		local token = buildToken
		local previousSelection = if preserveSelection then selected else nil
		for name, button in tabButtons do
			Screen.buttonColors(
				button,
				if name == filter then Theme.LobbyCyan else Theme.LobbyNavy,
				if name == filter then Theme.LobbyNavy else Theme.InkOnDark
			)
		end
		local items = itemsFor(filter)
		local nextSelection = items[1]
		for _, item in items do
			if
				previousSelection
				and item.kind == previousSelection.kind
				and item.id == previousSelection.id
			then
				nextSelection = item
			end
		end
		-- The shelf on show (and any hidden cards of a build this one replaces) stays until the swap, but stops
		-- answering clicks.
		local leaving = onShelf()
		for _, child in leaving do
			if child:IsA("GuiButton") then
				child.Interactable = false
			end
		end
		-- With no shelf on show (opening the Shop), the stage and panel take the first pick at once and the cards
		-- follow.
		local pickedEarly = #leaving == 0 and nextSelection ~= nil
		if pickedEarly then
			Shop.select(nextSelection :: Item)
		end
		-- A window's worth of cards, plus one half in view at the edge.
		local window = math.max(4, math.ceil(strip.AbsoluteWindowSize.X / (stripScale.Scale * (92 + 6))) + 1)
		local nextCards: { [string]: ShelfCard } = {}
		local nextGradients: { UIGradient } = {}
		local swapped = false
		local function swap()
			swapped = true
			retire(leaving)
			cards, shelfGradients = nextCards, nextGradients
			stopScroll()
			strip.CanvasPosition = Vector2.zero
			for _, card in nextCards do
				card.frame.Visible = true
			end
		end
		-- The stage and panel follow the new shelf a frame after it appears, so the two costs never share a frame.
		local function pick()
			if pickedEarly then
				refreshCards()
			elseif nextSelection then
				Shop.select(nextSelection)
			else
				selected = nil
				clearStage()
				idleButton.Visible, climbButton.Visible, playButton.Visible = false, false, false
				popButton.Visible = false
				refreshPanel()
				refreshCards()
			end
		end
		-- Nothing is built in the frame of the click itself; once the window is on show, the rest of the row (off
		-- screen) takes half the budget.
		buildingToken = token
		task.spawn(function()
			local started = -math.huge
			local picked = false
			for i, item in items do
				if os.clock() - started >= (if swapped then BUILD_BUDGET / 2 else BUILD_BUDGET) then
					task.wait()
					if token ~= buildToken or not holder.Parent then
						return
					end
					started = os.clock()
					if swapped and not picked then
						picked = true
						pick()
						task.wait()
						if token ~= buildToken or not holder.Parent then
							return
						end
						started = os.clock()
					end
				end
				local card = buildCard(i, item, nextGradients)
				nextCards[item.kind .. ":" .. item.id] = card
				if swapped then
					paintCard(card)
					card.frame.Visible = true
				elseif i >= window then
					swap()
					started = -math.huge
				end
			end
			if not swapped then
				swap()
			end
			if not picked then
				task.wait()
				if token ~= buildToken or not holder.Parent then
					return
				end
				pick()
			end
			buildingToken = 0
		end)
	end
	for _, name in FILTERS do
		local button = Screen.button(tabs, name, function()
			if filter ~= name then
				filter = name
				renderShelf()
			end
		end, { Name = name, Cue = "ui_tab_switch" })
		tabButtons[name] = button
	end
	Shop.renderShelf = renderShelf
	Shop.narrow = function(only: boolean)
		for name, button in tabButtons do
			button.Visible = not only or name == "BOOSTS"
		end
	end
	-- Build the pet portraits in the background, one a frame, so the first shelf to show them only clones them.
	task.spawn(function()
		for _, def in Config.Mascots do
			task.wait()
			if not holder.Parent then
				return
			end
			Preview.warmTile(def.id, 92)
		end
	end)

	refreshAll = function()
		balance.Text = Screen.format(if profile then profile.feathers or 0 else 0)
		refreshPanel()
		refreshCards()
	end

	local function layoutTabs()
		local gap = 8
		local width = math.floor((tabs.AbsoluteSize.X - 8 - (#FILTERS - 1) * gap) / #FILTERS)
		width = math.clamp(width, 90, if Screen.cell() == 3 then 114 else 96)
		for i, name in FILTERS do
			local button = tabButtons[name]
			button.Size = UDim2.fromOffset(width, 44)
			button.Position = UDim2.fromOffset(4 + (i - 1) * (width + gap), 3)
		end
	end
	tabs:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTabs)
	layoutTabs()

	local bounds = Vector2.zero
	local stageInset, stageTop = 0, 0
	local function placeStage()
		local u = focusBlend * focusBlend * (3 - 2 * focusBlend)
		local y = math.round(stageTop * (1 - u))
		local size = normalStageSize:Lerp(bounds, u)
		stageTopShift = stageTop - y
		stage.Position = UDim2.fromOffset(math.round(stageInset * (1 - u)), y)
		stage.Size = UDim2.fromOffset(math.round(size.X), math.round(size.Y))
	end

	-- The topbar is in device coordinates. The shop itself starts below it.
	-- Scale only the card window, keeping tabs, arrows and stage controls at touch size.
	local function layout(metrics: Screen.Metrics)
		local width, height = metrics.width, metrics.height
		local margin = metrics.padding
		local factor = math.clamp((height - 310) / 285, 0, 1)
		local inline = (height < 465 or game:GetService("UserInputService").TouchEnabled)
			and metrics.free >= 226
		local backW = if inline then 78 else 104
		local pillW = if inline then math.clamp(width * 0.158, 112, 136) else 204
		local lineY = if inline then metrics.barY - metrics.top else 8
		local start = if inline then metrics.barStart else margin
		local finish = if inline then metrics.barEnd else width - margin
		back.Position = if inline then UDim2.fromOffset(margin, 0) else UDim2.fromOffset(start, lineY)
		for _, b in { back, idleButton, climbButton, popButton, actionButton } do
			Screen.slim(b, inline, if b == actionButton then 9 else 7)
		end
		for _, b in tabButtons do
			Screen.slim(b, inline, 7)
		end
		for _, b in arrows do
			Screen.slim(b, inline, 6)
		end
		back.Size = UDim2.fromOffset(backW, 44)
		pill.Size = UDim2.fromOffset(pillW, if inline then 30 else 40)
		pill.Position = UDim2.fromOffset(finish, lineY + (if inline then 7 else 2))
		if Screen.cell() > 0 then
			pill.Size = UDim2.fromOffset(pillW, if inline then 38 else 46)
			pill.Position =
				UDim2.fromOffset(finish - (if inline then 0 else 4), lineY + (if inline then 3 else 0))
		end
		local mid = if inline
			then math.clamp(width / 2, start + 86, math.max(start + 86, finish - pillW - 86))
			else width / 2
		local room =
			math.max(0, 2 * math.min(mid - start - (if inline then 0 else backW), finish - pillW - mid) - 16)
		local captionH = if inline then 21 else 34
		title.Size = UDim2.fromOffset(math.min(300, room), captionH)
		title.Position = UDim2.fromOffset(mid, lineY - (if inline then 0 else 2))
		local calloutWidth = math.min(if Screen.skin and not inline then 280 else 380, room)
		subtitle.Size = UDim2.fromOffset(calloutWidth, 20)
		subtitle.TextSize = fittedSize(FEATHER_RATE, Theme.Title, 16, 9, math.max(1, calloutWidth - 4))
		subtitle.Position = UDim2.fromOffset(mid, lineY + captionH - 3)
		subtitle.Visible = not focused and room >= 140
		title.Visible = not focused and room >= 64
		signed = Screen.skin ~= nil and not inline and room >= 180
		nameSign.Visible = signed and not focused
		if signed then
			nameSign.Position = UDim2.fromOffset(mid, lineY - 3)
			nameSign.Size = UDim2.fromOffset(math.min(324, room), 70)
			title.Position += UDim2.fromOffset(0, 6)
			subtitle.Position += UDim2.fromOffset(0, 5)
		end
		backdrop.BackgroundTransparency = 0.92 + 0.08 * factor

		local scale = math.clamp(0.58 + (height - 310) * 0.0016, 0.5, 1)
		local stripTop = math.round(46 + (STRIP_TOP - 46) * factor)
		local shelfH = stripTop + math.ceil(STRIP_HEIGHT * scale) + 4
		local bottom = math.round(6 + 4 * factor)
		-- Boards with thick beams where there is room, thin plates on phones.
		local cell = Screen.cell()
		local roomy = cell == 3 and not inline
		local reach = if roomy then 8 * cell else cell
		local gutter = math.max(margin, reach + (if roomy then 2 else 4))
		local canopy = 0
		if cell > 0 then
			Screen.dress(shelf, if roomy then "board" else "plate", { deco = 0, seed = 3, small = roomy })
			Screen.dress(panel, if roomy then "board" else "plate", { deco = 0, seed = 8 })
			bottom = reach + (if roomy then 3 else 4)
			canopy = if roomy then 30 else 14
			awning.Position = UDim2.new(0.5, 0, 0, -canopy)
			awning.Size = UDim2.new(1, if roomy then 2 * reach - 12 else 0, 0, 9 * cell)
			shelfH += if roomy then 4 else 8
			stripTop += if roomy then 0 else 6
			tabs.Position = UDim2.fromOffset(if roomy then 14 else 10, if roomy then 2 else 6)
			tabs.Size = UDim2.new(1, if roomy then -28 else -20, 0, 52)
		end
		shelf.Size = UDim2.new(1, -2 * gutter, 0, shelfH)
		shelf.Position = UDim2.new(0.5, 0, 1, -bottom)
		stripScale.Scale = scale
		local arrowX = if roomy then 16 elseif cell > 0 then 10 else 8
		stripSlot.Position = UDim2.fromOffset(arrowX + 52, stripTop)
		stripSlot.Size =
			UDim2.fromOffset(math.max(1, width - 2 * gutter - 2 * arrowX - 104) / scale, STRIP_HEIGHT)
		for side, arrow in arrows do
			arrow.Position = UDim2.new(
				if side < 0 then 0 else 1,
				-side * arrowX,
				0,
				stripTop + (CardArt.CROWN_ROOM + CARD_HEIGHT / 2) * scale
			)
			arrow.Size = UDim2.fromOffset(44, math.max(44, math.floor(88 * scale)))
		end
		stageTop = if inline then 2 + cell elseif cell > 0 then 80 else 64
		stageInset = margin
		local panelW = math.clamp(math.round(width * (0.44 - 0.1 * factor)), 248, 320)
		local bodyH =
			math.max(1, height - stageTop - bottom - shelfH - (if cell > 0 then canopy + 4 else margin))
		-- The details board starts beside the name sign, just under the feather count.
		local panelTop = if roomy then stageTop + 2 else stageTop
		local panelH = if roomy then stageTop + bodyH - panelTop - reach else bodyH
		panel.Position = UDim2.new(1, -gutter - panelW, 0, panelTop)
		panel.Size = UDim2.fromOffset(panelW, panelH)
		fitPanel(panelW, panelH)
		normalStageSize = Vector2.new(width - panelW - 2 * margin - gutter - reach, bodyH)
		bounds = Vector2.new(width, height)
		controls.Position = UDim2.new(0.5, 0, 1, -4)
		controlWidth = if inline then 70 else 89
		placeControls()
		placeStage()
	end
	Shop.resize = layout
	relayout = function()
		subtitle.Visible = not focused and subtitle.Size.X.Offset >= 140
		placeStage()
	end

	-- One frame loop, only while the shop is open.
	local frameConnection: RBXScriptConnection? = nil
	holder.Destroying:Once(function()
		clearStage()
		sky.destroy()
		if frameConnection then
			frameConnection:Disconnect()
		end
	end)
	function Shop.setRunning(on: boolean)
		if frameConnection then
			frameConnection:Disconnect()
			frameConnection = nil
		end
		if not on then
			clearStage()
			clearShelf()
			return
		end
		local accentClock = 0
		frameConnection = RunService.RenderStepped:Connect(function(dt)
			accentClock += dt
			local offset =
				Vector2.new(if Screen.reduceMotion then 0 else math.sin(accentClock * 1.9) * 0.3, 0)
			if panelGradient.Enabled then
				panelGradient.Offset = offset
			end
			for _, gradient in shelfGradients do
				gradient.Offset = offset
			end
			stageClock += dt
			-- Glide the stage between the normal Shop layout and the full-width ascent stage.
			local focusTarget = if focused then 1 else 0
			if focusBlend ~= focusTarget then
				focusBlend = if Screen.reduceMotion or math.abs(focusTarget - focusBlend) < 0.01
					then focusTarget
					else focusBlend + (focusTarget - focusBlend) * (1 - math.exp(-dt * 12))
				placeStage()
			end
			local stageSize = stage.AbsoluteSize
			if stageMascot then
				local def = Catalog.mascot(stagePet)
				local rank = Catalog.rank(def.rarity)
				if selected and selected.kind == "Skin" then
					-- A stand-in for the answer clock, so a fuse can be seen burning.
					stageMascot.clock(math.clamp(1.15 - stageClock % 8 / 7, 0, 1))
				end
				if stageMode == "pop" and stageClock >= popEndsAt then
					if popAgain then
						popBalloon()
					elseif stageClock >= popEndsAt + POP_REST then
						returnBalloons()
						stageMode = "idle"
						paintToggle()
					end
				end
				-- Reduce Motion still shows the static climb pose; only the moving wind streaks stop.
				local climbing = stageMode == "climb"
				local sequence = selected ~= nil and ASCENT_PREVIEW[selected.id] == true
				local age: number?, alpha: number? = nil, nil
				local windup: number? = nil -- negative seconds: the wind-up a round plays before it takes off
				local duration = if Screen.reduceMotion
					then STILL_SECONDS
					else PrimeClimb.SECONDS[PREVIEW_TRIPS]
				if sequence then
					local startsAt = ascentAt
					if startsAt and stageClock - startsAt >= duration then
						-- Landed: the mascot is back in its lobby idle pose, with no reveal and no clouds, and
						-- the Shop layout returns.
						ascentAt, ascentLaunched = nil, false
						stageMode = "idle"
						paintToggle()
						setFocus(false)
					elseif startsAt and stageClock >= startsAt then
						-- The same timed flight a round drives: age and alpha feed the wind-up, dash, ghosts,
						-- cloud kick, S-wave tail and the RUUFF / PFFfff cues.
						age = stageClock - startsAt
						alpha = flightAlpha(age :: number, duration)
						if not ascentLaunched then
							ascentLaunched = true
							stageMascot.setCount(3, false, PREVIEW_LEVEL)
						end
					elseif not startsAt and climbing then
						-- A run cut short by closing the Shop: show the toggle at rest.
						stageMode = "idle"
						paintToggle()
					end
					climbing = age ~= nil
					if startsAt and not age and stageClock > startsAt - Config.CenterGlideSeconds then
						windup = stageClock - startsAt
					end
				elseif climbing and not Screen.reduceMotion and stageClock >= nextStageLaunch then
					stageMascot.setCount(3, false, 4)
					nextStageLaunch = stageClock + 3.2
				end
				-- The ascent preview keeps the mascot's normal Shop size and height while the stage widens;
				-- the stage's centre line (the screen centre in stage mode) carries it horizontally.
				local scale, pivot = Mascot.fitShowcase(
					stageMascot.showcaseBounds(climbing),
					if sequence and normalStageSize.X > 0
						then normalStageSize
						else stageSize - Vector2.new(0, stackedRoom)
				)
				stageMascot.layout(scale)
				-- Stage mode glides the anchor onto the stage's centre line (X = 0.5 of the screen).
				local centred = focusBlend * focusBlend * (3 - 2 * focusBlend)
				stageMascot.perch(pivot.X * (1 - centred), 0)
				local remaining = if sequence
					then stageMascot.update(
						0,
						dt,
						stageClock,
						pivot.Y + stageTopShift,
						nil,
						age or windup,
						alpha,
						duration
					)
					else stageMascot.update(
						if climbing then 400 else 0,
						dt,
						stageClock,
						pivot.Y,
						climbing
					)
				local skyAlpha = if alpha then alpha else 1
				if stageSky and climbing and skyAlpha > 0 then
					sky.play(
						stageSky,
						skyAlpha,
						MascotSpectacle.anchor(showcase, stageSky),
						MascotSpectacle.cycles(showcase, stageSky),
						age,
						MascotSpectacle.impactAnchor(showcase, stageSky),
						controls.AbsolutePosition.Y
					)
				else
					sky.stop()
				end
				local streakCount = if climbing
						and not Screen.reduceMotion
						and not stageSky
					then math.min(#streaks, 84 + rank * 10, remaining)
					else 0
				for i, s in streaks do
					s.Visible = i <= streakCount
					if s.Visible then
						-- Per-streak hash: every streak keeps its own lane, speed, length, width and opacity.
						local middle = i % 5 == 0
						local x = if middle
							then 0.32 + hash(i, 1) * 0.36
							elseif i % 2 == 0 then 0.02 + hash(i, 1) * 0.30
							else 0.68 + hash(i, 1) * 0.30
						local crisp = hash(i, 2) < 0.4 and not middle
						local speed = (200 + rank * 42) * (0.55 + hash(i, 3) * 1.15)
						local y = ((stageClock * speed + hash(i, 4) * 900) % (stageSize.Y + 160)) - 80
						s.Size = UDim2.fromOffset(
							if crisp then 2 + hash(i, 5) * 1.5 else 1.5 + hash(i, 5),
							(20 + rank * 6) * (0.5 + hash(i, 6) * 1.4)
						)
						s.Position = UDim2.new(x, 0, 0, y)
						s.BackgroundTransparency = if crisp
							then 0.15 + hash(i, 7) * 0.25
							else 0.55 + hash(i, 7) * 0.3
					end
				end
			elseif act then
				local now = act
				if stageClock >= now.startsAt then
					-- Reduce Motion shows one still moment, without gaps.
					now.startsAt = stageClock + now.seconds + (if Screen.reduceMotion then 0 else EMOTE_REST)
					local score = Config.EmoteScores[math.random(#Config.EmoteScores)]
					now.pet.emote(now.id, { score = score, rival = now.target, side = 1 })
					if now.target then
						now.target.struck(now.id, { side = 1 })
					end
					-- It repeats without its sound, which may ring out over the next start.
					if now.loud then
						now.loud = false
						Sounds.hushEmote()
						Sounds.emote(now.id, true)
					end
				end
				local own = now.pet.showcaseBounds(false)
				local other = if now.target then now.target.showcaseBounds(false) else nil
				local top = if other then math.min(own.Min.Y, other.Min.Y) else own.Min.Y
				local low = if other then math.max(own.Max.Y, other.Max.Y) else own.Max.Y
				local width = own.Width + (if other then other.Width + EMOTE_BETWEEN else 0)
				local whole =
					Rect.new(-width / 2 - EMOTE_BESIDE, top - EMOTE_ABOVE, width / 2 + EMOTE_BESIDE, low)
				local scale, pivot = Mascot.fitShowcase(whole, stageSize)
				local x = pivot.X - (width / 2 + own.Min.X) * scale
				now.pet.layout(scale)
				now.pet.perch(x, 0)
				now.pet.update(0, dt, stageClock, pivot.Y, false)
				if now.target and other then
					now.target.layout(scale)
					now.target.perch(pivot.X + (width / 2 - other.Max.X) * scale, 0)
					now.target.update(0, dt, stageClock, pivot.Y, false)
				end
			end
			sky.update(dt)
		end)
	end
end

Shop.resize = function(_metrics: Screen.Metrics) end
Shop.currentAction = nil :: (() -> ())?
Shop.select = function(_item: Item, _heard: boolean?) end
Shop.renderShelf = function(_preserveSelection: boolean?) end
Shop.setRunning = function(_on: boolean) end
Shop.narrow = function(_only: boolean) end

-- only: just this section, without the other tabs.
function Shop.open(section: string?, context: { roomId: number, promptId: string }?, only: boolean?)
	Shop.narrow(only == true)
	filter = SECTION_TO_FILTER[section or "Mascots"] or "ALL"
	round = context
	holder.Visible = true
	hideBehind(true)
	Shop.renderShelf()
	refreshAll()
	Shop.setRunning(true)
end

function Shop.shade(): Frame
	return holder
end

function Shop.isOpen(): boolean
	return holder.Visible
end

function Shop.close()
	if holder.Visible then
		hideBehind(false)
	end
	holder.Visible = false
	round = nil
	Shop.setRunning(false)
end

-- What the player last pressed for, until the profile shows it.
local function answered(before: { [string]: any }?, p: { [string]: any })
	local want = asked
	if not want or not before then
		return
	end
	if os.clock() - want.at > 180 then
		asked = nil
		return
	end
	local kind, id = want.kind, want.id
	if kind == "Boost" then
		local function count(from: { [string]: any }): number
			return ((from.tokens or {})[id] or 0) + (if (from.passes or {})[id] then 1 else 0)
		end
		if count(p) > count(before) then
			asked = nil
			Sounds.play("ui_robux_grant")
		end
		return
	end
	local list = OWNERSHIP_KEYS[kind]
	local function has(from: { [string]: any }): boolean
		return table.find(from[list] or {}, id) ~= nil
	end
	local worn = `equipped{kind}`
	if has(p) and not has(before) then
		asked = nil
		local def = if kind == "Mascot" then Catalog.mascot(id) else nil
		Sounds.play(if def and def.vip then "ui_robux_grant" else "ui_buy")
	elseif kind == "Emote" then
		local on = table.find(p.emoteBar or {}, id) ~= nil
		if on ~= (table.find(before.emoteBar or {}, id) ~= nil) then
			asked = nil
			Sounds.play("ui_equip")
		end
	elseif p[worn] == id and before[worn] ~= id then
		asked = nil
		if kind ~= "Mascot" or not Sounds.voice(id) then
			Sounds.play("ui_equip")
		end
	end
end

function Shop.refresh(p: { [string]: any })
	local previousProfile = profile
	answered(previousProfile, p)
	profile = p
	if holder and holder.Visible then
		if filter == "OWNED" and ownershipChanged(previousProfile, p) then
			Shop.renderShelf(true)
		end
		refreshAll()
	end
end

return Shop
