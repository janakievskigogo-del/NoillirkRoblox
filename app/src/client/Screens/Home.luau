--!strict
-- Noillirk lobby: one idle screen over the pond clearing. Nothing here starts a round by itself; the
-- player picks a mode and presses BEGIN ASCENT (solo) or PLAY MULTIPLAYER (rooms). Sign, pet and panel are in the
-- middle, SHOP on the left, the Ranked board on the right edge, the feathers and the friend boost in the bottom left
-- corner.

local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local RunSettings = require(Shared.RunSettings)
local Rewards = require(Shared.Rewards)
local Theme = require(Shared.Theme)
local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)
local Locks = require(script.Parent.Locks)
local ModeTab = require(script.Parent.ModeTab)
local RankBoard = require(script.Parent.RankBoard)
local SideMenu = require(script.Parent.SideMenu)
local Toolbar = require(script.Parent.Toolbar)

type Actions = {
	solo: () -> (),
	multiplayer: () -> (),
	openRanked: () -> (),
	openRankInfo: () -> (),
	shop: () -> (),
	top: () -> (),
	invite: () -> (),
	mode: (string) -> (),
	hatch: () -> (),
}

local Home = {}
local GAP = ModeTab.WOOD -- between DAILY and CLASSIC
local PILL_HEIGHT = 44
-- The atlas contains only Home's cut-out artwork. Offsets and dimensions are
-- source pixels. The panel's four buttons are drawn (ModeTab).
local SHEET = "rbxassetid://113327242999579"
local RECTS: { [string]: { number } } = {
	Sign = { 4, 4, 600, 280 },
	Dock = { 4, 288, 740, 346 },
	Balance = { 616, 4, 224, 93 },
}
-- The panel is painted for buttons that almost touch. The wood between them is about half as thick as its side posts, so
-- it stands LONGER art rows taller: the last of the posts' planks above the seam at row 475 is shown twice.
local LONGER = 12
local TALL = 128 + LONGER / 2 -- of the buttons' part, in the panel's units
-- Its pieces, in art pixels: x, width, y, height in the atlas; x, y, width on the panel.
local PANEL = {
	{ 4, 740, 288, 189, 4, 288, 740 },
	-- Starts right of the lantern, whose foot is on the same rows.
	{ 70, 674, 463, 14, 70, 475, 674 },
	{ 4, 740, 475, 159, 4, 487, 740 },
	-- The wall behind the buttons: the left post's planks, straight across.
	{ 106, 24, 472, 51, 101, 326, 598 },
	{ 106, 24, 375, 102, 101, 375, 598 },
	{ 106, 24, 463, 14, 101, 475, 598 },
	{ 106, 24, 475, 39, 101, 487, 598 },
	-- The right post is the left one mirrored, so that the planks meet it too.
	{ 81, -21, 362, 115, 697, 362, 21 },
	{ 81, -21, 463, 14, 697, 475, 21 },
	{ 81, -21, 475, 61, 697, 487, 21 },
	-- Plain shade over a pale scrap by the big mushroom's foot.
	{ 702, 6, 577, 7, 686, 589, 12 },
}
-- The panel's little mushroom stands in front of PLAY MULTIPLAYER: the rows of it that the button would cover, cut from
-- the panel's own art. The last one is plain shade, laid (dx to the left) over a scrap beside the big mushroom's foot.
local FRONT = {
	{ 97, 569, 16, 8, 0 },
	{ 91, 576, 24, 11, 0 },
	{ 97, 586, 11, 6, 0 },
	{ 702, 580, 6, 4, 6 },
}
-- The sign's two ropes: where they start in its art, and how wide they are.
local ROPES = { { 116, 24 }, { 467, 25 } }

-- The feathers' frame, longer than its art.
local COIN = Vector2.new(272, 93)

local function sprite(parent: GuiObject, key: string, layer: number): ImageLabel
	local rect = RECTS[key]
	return Ui.make("ImageLabel", {
		Name = key .. "Art",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Image = SHEET,
		ImageRectOffset = Vector2.new(rect[1], rect[2]),
		ImageRectSize = Vector2.new(rect[3], rect[4]),
		ZIndex = layer,
		Parent = parent,
	})
end

-- Locked buttons (Locks) wear their art dark and do not light up.
local DARK = Color3.fromRGB(105, 111, 128)
local dark: { [ImageLabel]: boolean? } = {}
local function shade(art: ImageLabel, on: boolean)
	dark[art] = if on then true else nil
	art.ImageColor3 = if on then DARK else Color3.new(1, 1, 1)
end

-- What a button's drawing lies on; its colour tints the drawing. The original labels and hit targets keep working if
-- the atlas is unavailable.
local function face(button: TextButton): ImageLabel
	local art = Ui.make("ImageLabel", {
		Name = "Art",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = button,
	})
	-- Centred, so it can swell in place.
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art:SetAttribute("Rest", art.Position)
	local function highlight()
		if not dark[art] then
			art.ImageColor3 = Color3.fromRGB(255, 237, 196)
		end
	end
	local function clear()
		if not dark[art] then
			art.ImageColor3 = Color3.new(1, 1, 1)
		end
	end
	button.MouseEnter:Connect(highlight)
	button.MouseLeave:Connect(clear)
	button.SelectionGained:Connect(highlight)
	button.SelectionLost:Connect(clear)
	return art
end

local function removeFill(control: GuiObject)
	control.BackgroundTransparency = 1
	local outline = control:FindFirstChildOfClass("UIStroke")
	if outline then
		outline.Enabled = false
	end
end

function Home.create(parent: GuiObject, actions: Actions, overlayParent: Instance)
	local root = Screen.frame(parent, { Name = "Home", Size = UDim2.fromScale(1, 1) })
	local locks: any = nil
	-- Runs a button unless the unopened egg still locks it.
	local function gated(key: string, action: () -> ()): () -> ()
		return function()
			if not locks.blocked(key) then
				action()
			end
		end
	end

	local pill = Screen.panel(
		root,
		{ Name = "Balance", BackgroundColor3 = Theme.LobbyNavy, Skin = false },
		Theme.LobbyCyan
	)
	Ui.corner(20).Parent = pill
	Toolbar.symbol(pill, "Feather", Theme.Gold, UDim2.new(0, 18, 0.5, 0))
	local balance = Screen.label(pill, "", {
		Size = UDim2.new(1, -38, 1, 0),
		Position = UDim2.fromOffset(32, 0),
		Font = Enum.Font.GothamBold,
		MaxTextSize = 24,
	})
	Screen.singleLine(balance)
	local function free(): boolean
		return root.Visible and parent.Visible and parent.Interactable
	end
	local board = RankBoard.create(
		root,
		gated("Ranked", function()
			if free() then
				actions.openRanked()
			end
		end),
		gated("Ranked", function()
			if free() then
				actions.openRankInfo()
			end
		end)
	)
	local menu = SideMenu.create(root, {
		Shop = gated("Shop", actions.shop),
		-- New players may look at the boards too.
		Top = function()
			if free() then
				actions.top()
			end
		end,
	})

	-- FRIENDS +20%: what friends in the server add to a climb's Feathers. It opens Roblox's invite window. Players with
	-- an unopened egg do not have it yet.
	local boost = Screen.button(
		root,
		"",
		function()
			if free() then
				actions.invite()
			end
		end,
		{ Name = "FriendBoost", Skin = false, Outlined = false, BackgroundTransparency = 1, Visible = false }
	)
	boost:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if boost.BackgroundTransparency ~= 1 then
			boost.BackgroundTransparency = 1
		end
	end)
	local boostArt = Screen.frame(boost, { Name = "Art" })
	local boostLight = Screen.frame(boostArt, {
		Name = "Light",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.86,
		Visible = false,
		ZIndex = 4,
	})
	for signal, on in
		{
			[boost.MouseEnter] = true,
			[boost.SelectionGained] = true,
			[boost.MouseLeave] = false,
			[boost.SelectionLost] = false,
		} :: { [any]: boolean }
	do
		signal:Connect(function()
			boostLight.Visible = on
		end)
	end
	local friends = 0
	local boostCell, boostSize = 0, Vector2.zero
	local writeBoost: ((string, Color3?) -> ())? = nil
	local function showBoost()
		if writeBoost then
			writeBoost(
				`+{math.round(Rewards.friendShare(friends) * 100)}%`,
				if friends > 0 then Color3.fromHex("#8DF0A0") else Color3.fromHex("#FFF3DC")
			)
		end
	end
	local function drawBoost(size: Vector2, cell: number)
		if cell == boostCell and size == boostSize then
			return
		end
		boostCell, boostSize = cell, size
		for _, child in boostArt:GetChildren() do
			if child.Name == "Icon" or child.Name == "Words" then
				child:Destroy()
			end
		end
		local w, h = size.X, size.Y
		boostArt.Size = UDim2.fromOffset(w, h)
		boostLight.Position = UDim2.fromOffset(2 * cell, 2 * cell)
		boostLight.Size = UDim2.fromOffset(w - 4 * cell, h - 4 * cell)
		Screen.dress(boostArt, "boost", { cell = cell, theme = "forest" })
		local big = h >= 48
		RewardArt.icon(boostArt, "folk", if big then 27 else 18, h / 2 - cell, 2, false)
		if big then
			RewardArt.words(
				boostArt,
				"FRIENDS",
				51,
				14,
				12.5,
				{ align = "Left", color = Color3.fromHex("#B9C3D6") }
			)
		end
		local _, write = RewardArt.words(
			boostArt,
			"",
			if big then 51 else 33,
			if big then 31 else h / 2 - 1,
			if big then 17 else 13,
			{ align = "Left" }
		)
		writeBoost = write
		RewardArt.icon(boostArt, "plus", w - h / 2, h / 2 - cell, if big then 3 else 2, false)
		showBoost()
	end

	local logo = Screen.frame(root, { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0) })
	Screen.label(logo, "NOILLIRK", {
		Font = Theme.Title,
		Position = UDim2.fromOffset(4, 5),
		Size = UDim2.fromScale(1, 1),
		MaxTextSize = 84,
		TextColor3 = Theme.LobbyNavy,
	})
	Screen.label(logo, "NOILLIRK", {
		Font = Theme.Title,
		Size = UDim2.fromScale(1, 1),
		MaxTextSize = 84,
		TextColor3 = Color3.new(1, 1, 1),
	})

	local dock = Screen.frame(root, { Name = "LobbyActions", AnchorPoint = Vector2.new(0.5, 1) })
	local pills = Screen.row(dock, PILL_HEIGHT)
	local pillButtons: { [string]: TextButton } = {}
	local pillList: { GuiObject } = {}
	for _, mode in { "Daily", "Classic" } do
		local button = Screen.button(
			pills,
			string.upper(mode),
			gated(mode, function()
				actions.mode(mode)
			end),
			{ Name = mode, Skin = false }
		)
		pillButtons[mode] = button
		table.insert(pillList, button)
	end
	Screen.columns(pills, pillList, GAP)
	local solo = Screen.button(dock, "▲ BEGIN ASCENT ▲", function()
		if locks.ready() then
			actions.hatch()
		else
			actions.solo()
		end
	end, { Name = "BeginAscent", Font = Theme.Title, Skin = false, Cue = "ui_primary_btn" })
	Screen.buttonColors(solo, Theme.LobbyCoral, Color3.new(1, 1, 1))
	local multi = Screen.button(dock, "PLAY MULTIPLAYER", actions.multiplayer, {
		Name = "PlayMultiplayer",
		Skin = false,
		Font = Theme.Title,
		BackgroundColor3 = Theme.LobbyNavy,
	})

	local sign = sprite(logo, "Sign", 4)
	-- A soft pool of lamplight falls on the live scenery behind the dock.
	for radius = 16, 40, 4 do
		local light = Screen.frame(dock, {
			Name = "Lamplight",
			Position = UDim2.fromOffset(-32 - radius, 41 - radius),
			Size = UDim2.fromOffset(radius * 2, radius * 2),
			BackgroundColor3 = Color3.fromRGB(255, 177, 35),
			BackgroundTransparency = 0.945 + (radius - 16) * 0.0015,
			ZIndex = -1,
		})
		Ui.corner(radius).Parent = light
	end
	-- The panel includes the lantern on its left, hence the asymmetric inset.
	local panel = Screen.frame(dock, {
		Name = "Panel",
		Position = UDim2.fromOffset(-49, -19),
		Size = UDim2.fromOffset(370, 173 + LONGER / 2),
		ZIndex = 0,
	})
	local paintedTall = RECTS.Dock[4] + LONGER
	for i, part in PANEL do
		local x, wide, y, tall, atX, atY, atWide = table.unpack(part)
		local piece = sprite(panel, "Dock", i)
		piece.Name = "Piece" .. i
		piece.ImageRectOffset = Vector2.new(if wide < 0 then x - wide else x, y)
		piece.ImageRectSize = Vector2.new(wide, tall) -- a negative width mirrors it
		piece.Position =
			UDim2.fromScale((atX - RECTS.Dock[1]) / RECTS.Dock[3], (atY - RECTS.Dock[2]) / paintedTall)
		piece.Size = UDim2.fromScale(atWide / RECTS.Dock[3], tall / paintedTall)
	end
	local dockScale = Ui.make("UIScale", { Parent = dock })
	local modeArt: { [string]: ImageLabel } = {}
	local modeTabs: { [string]: ModeTab.Tab } = {}
	for mode, button in pillButtons do
		modeArt[mode] = face(button)
		local side = if mode == "Daily" then "left" else "right"
		modeTabs[mode] = ModeTab.create(button, modeArt[mode], mode, { panel = dock, step = 0, side = side })
	end
	local soloTab = ModeTab.create(solo, face(solo), "Begin", { panel = dock, step = 1 }, "BEGIN ASCENT")
	local multiArt = face(multi)
	local multiTab =
		ModeTab.create(multi, multiArt, "Multiplayer", { panel = dock, step = 2 }, "PLAY MULTIPLAYER")
	local front =
		Screen.frame(dock, { Name = "Front", Position = panel.Position, Size = panel.Size, ZIndex = 4 })
	for i, rect in FRONT do
		Ui.make("ImageLabel", {
			Name = "Piece" .. i,
			BackgroundTransparency = 1,
			Image = SHEET,
			ImageRectOffset = Vector2.new(rect[1], rect[2]),
			ImageRectSize = Vector2.new(rect[3], rect[4]),
			-- In shares of the panel's art: an offset would round its half pixels away.
			Position = UDim2.fromScale(
				(rect[1] - rect[5] - RECTS.Dock[1]) / RECTS.Dock[3],
				(rect[2] + LONGER - RECTS.Dock[2]) / paintedTall
			),
			Size = UDim2.fromScale(rect[3] / RECTS.Dock[3], rect[4] / paintedTall),
			Parent = front,
		})
	end
	-- Only the plain middle of the feathers' frame gets longer; its corners and the feather keep their shape. (Not a
	-- nine-slice: Roblox scales those wrongly on phones.)
	local coinArt = {}
	for i, columns in { { 0, 100 }, { 100, 100 }, { 200, 24 } } do
		local piece = sprite(pill, "Balance", 2)
		piece.Name ..= i
		piece.ImageRectOffset += Vector2.new(columns[1], 0)
		piece.ImageRectSize = Vector2.new(columns[2], RECTS.Balance[4])
		coinArt[i] = piece
	end
	local function sizeCoins(width: number, height: number)
		local shrink = height / COIN.Y
		local left, right = math.round(100 * shrink), math.round(24 * shrink)
		pill.Size = UDim2.fromOffset(width, height)
		coinArt[1].Size = UDim2.new(0, left, 1, 0)
		coinArt[2].Position, coinArt[2].Size = UDim2.fromOffset(left, 0), UDim2.new(1, -left - right, 1, 0)
		coinArt[3].Position, coinArt[3].Size = UDim2.new(1, -right, 0, 0), UDim2.new(0, right, 1, 0)
		balance.Size = UDim2.new(1, -math.round(98 * shrink), 0.55, 0)
		balance.Position = UDim2.new(0, math.round(76 * shrink), 0.24, 0)
	end
	balance.ZIndex = 3
	balance.TextColor3 = Color3.fromRGB(255, 243, 220)
	local function showArt()
		if not root.Parent then
			return
		end
		for _, child in logo:GetChildren() do
			if child:IsA("TextLabel") then
				child.Visible = false
			end
		end
		removeFill(pill)
		for _, child in pill:GetChildren() do
			if child:IsA("Frame") then
				child.Visible = false
			end
		end
		for _, button in { solo, multi, pillButtons.Daily, pillButtons.Classic } do
			removeFill(button)
			button.TextTransparency = 1
			-- Screen's shared hover behavior normally restores a solid fill.
			button:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
				if button.BackgroundTransparency ~= 1 then
					button.BackgroundTransparency = 1
				end
			end)
		end
	end

	local dockUnit = 2 -- px per padlock pixel, inside the dock's own scale
	locks = Locks.create({
		root = root,
		closed = {
			Ranked = { button = board.button, art = board.art, lock = board.lock, spot = board.lockSpot },
			Shop = {
				button = menu.squares.Shop.button,
				art = menu.squares.Shop.art,
				lock = menu.squares.Shop.lock,
				spot = menu.squares.Shop.lockSpot,
			},
			Daily = {
				button = pillButtons.Daily,
				art = modeArt.Daily,
				swell = true,
				lock = function(on: boolean)
					shade(modeArt.Daily, on)
				end,
				spot = function(): (UDim2, number)
					return UDim2.fromScale(0.86, 0.48), dockUnit
				end,
			},
		},
		multi = {
			art = multiArt,
			friends = function(on: boolean)
				multiTab.say(if on then "JOIN A FRIEND" else "PLAY MULTIPLAYER")
			end,
		},
		begin = function(egg: boolean)
			if egg then
				soloTab.say("OPEN THE EGG", "Egg")
			else
				soloTab.say("BEGIN ASCENT")
			end
		end,
	})
	-- Tapping the egg itself opens it too, once it is ready.
	local eggTap: TextButton = Ui.make("TextButton", {
		Name = "OpenEggTap",
		Text = "",
		BackgroundTransparency = 1,
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		Parent = root,
	})
	eggTap.Activated:Connect(function()
		Sounds.press("ui_primary_btn")
		actions.hatch()
	end)
	local games: number? = nil
	local covered = false
	local function showSides()
		boost.Visible = games == nil and not covered
		menu.root.Visible = not covered
	end
	local signTop = 0

	-- The Settings gear sits in Roblox's own top row on every screen; the lobby only slides it in with the rest.
	local topbar = overlayParent.Parent and overlayParent.Parent:FindFirstChild("Topbar")
	local gear = topbar and topbar:FindFirstChild("Settings")
	local dots = topbar and topbar:FindFirstChild("Dots")
	local gearRest = UDim2.new()
	local gearShift = Vector2.zero
	-- Arrival slides the controls in: every control keeps its resting place and adds its current shift.
	local resting: { [GuiObject]: UDim2 } = {}
	local shifts: { [GuiObject]: Vector2 } = {}
	local function place(control: GuiObject, position: UDim2)
		resting[control] = position
		local shift = shifts[control]
		control.Position = if shift then position + UDim2.fromOffset(shift.X, shift.Y) else position
	end
	local function syncGear()
		if gear and gear:IsA("TextButton") and root.Visible then
			gear.Position = gearRest + UDim2.fromOffset(gearShift.X, gearShift.Y)
		end
		if dots and dots:IsA("GuiObject") then
			dots.Position = UDim2.fromOffset(gearShift.X, gearShift.Y)
		end
	end
	-- Ranked stands at the right edge with room for the wings of the look it shows.
	local boardRight, boardY = 0, 0
	local function seatBoard()
		place(board.root, UDim2.fromOffset(math.round(boardRight - board.reach()), boardY))
	end
	-- The sign's ropes, repeated up to the top of the screen where the sign hangs lower.
	local ropes: { ImageLabel } = {}
	local function hangRopes(k: number, above: number)
		local tall = math.max(4, math.round(40 * k))
		-- Two more above the screen, for the bounce when the sign drops in.
		local count = 2 * (math.ceil(above / tall) + 2)
		for i = #ropes, count + 1, -1 do
			ropes[i]:Destroy()
			ropes[i] = nil
		end
		for i = 1, count do
			local rope = ropes[i]
			if not rope then
				rope = sprite(logo, "Sign", 3)
				rope.Name = "Rope"
				ropes[i] = rope
			end
			local side, up = if i % 2 == 1 then ROPES[1] else ROPES[2], (i + 1) // 2
			rope.ImageRectOffset = Vector2.new(RECTS.Sign[1] + side[1], RECTS.Sign[2] + 1)
			rope.ImageRectSize = Vector2.new(side[2], 40)
			rope.Position = UDim2.fromOffset(math.round(side[1] * k), -up * tall)
			rope.Size = UDim2.fromOffset(math.max(2, math.round(side[2] * k)), tall)
		end
	end

	local content = game:GetService("ContentProvider")
	if content then
		task.spawn(function()
			content:PreloadAsync({ sign }, function(_, status)
				if status == Enum.AssetFetchStatus.Success then
					showArt()
				end
			end)
		end)
	end

	local dailyOn = false
	-- The selected run settings no longer show on the lobby; only the Daily / Classic pill lights up.
	local function paintMode(_selection: RunSettings.Settings?, dailySelected: boolean?)
		if dailySelected ~= nil then
			dailyOn = dailySelected
		end
		local active = if dailyOn then "Daily" else "Classic"
		for mode, button in pillButtons do
			local on = mode == active
			modeTabs[mode].select(on)
			Screen.buttonColors(
				button,
				if on then Theme.LobbyCyan else Theme.LobbyNavy,
				if on then Theme.LobbyNavy else Theme.InkOnDark
			)
		end
	end

	local function settle()
		for control, position in resting do
			place(control, position)
		end
		syncGear()
	end

	return {
		root = root,
		-- Finished games in the Cracked Egg, or nil once it has been opened.
		egg = function(finished: number?)
			games = finished
			locks.stage(finished)
			seatBoard()
			eggTap.Visible = finished == 3
			showSides()
		end,
		-- The Rewards window is open: on a phone held sideways its tabs stand where these are.
		covered = function(on: boolean)
			local over = on and Screen.cell() == 2 and root.AbsoluteSize.X > root.AbsoluteSize.Y
			if over ~= covered then
				covered = over
				showSides()
			end
		end,
		nudge = locks.nudge,
		-- Friends in this server.
		friends = function(number: number)
			if friends ~= number then
				friends = number
				showBoost()
			end
		end,
		-- The feathers once more over an open window's dim, and a way to change their number.
		wallet = function(over: GuiObject): (number) -> ()
			local copy = pill:Clone()
			copy.Name = "Wallet"
			copy.ZIndex = 6
			copy.Parent = over
			local function follow()
				local offset = pill.AbsolutePosition - over.AbsolutePosition
				copy.Position = UDim2.fromOffset(offset.X, offset.Y)
				copy.Size = UDim2.fromOffset(pill.AbsoluteSize.X, pill.AbsoluteSize.Y)
			end
			follow()
			local moved = pill:GetPropertyChangedSignal("AbsolutePosition"):Connect(follow)
			copy.Destroying:Once(function()
				moved:Disconnect()
			end)
			local label = copy:FindFirstChildOfClass("TextLabel")
			if label then
				Screen.singleLine(label)
			end
			return function(number: number)
				if label then
					label.Text = Screen.format(number)
				end
			end
		end,
		scene = locks.scene,
		sceneEnd = locks.finished,
		tick = function(dt: number)
			locks.update(dt)
			if root.Visible and parent.Visible then
				board.tick(dt)
			end
		end,
		-- The hanging name sign; open windows take its place.
		sign = function(shown: boolean)
			logo.Visible = shown
		end,
		-- The top of the hatch sign in px from the top of the lobby.
		signTop = function(): number
			return root.AbsolutePosition.Y + root.AbsoluteSize.Y + signTop
		end,
		-- Slides the lobby away for a scene: 0 at rest, 1 gone. The sign goes up, the panel and the feathers down, the
		-- squares and the board to their own sides.
		slide = function(away: number)
			local size = root.AbsoluteSize
			-- Far enough that the sign also clears the top bar.
			local rise = math.max(
				size.Y * 0.42,
				resting[logo].Y.Offset + logo.AbsoluteSize.Y + GuiService:GetGuiInset().Y + 14
			)
			local down = Vector2.new(0, away * size.Y * 0.62)
			shifts[logo], gearShift = Vector2.new(0, -away * rise), Vector2.new(0, -away * 70)
			shifts[dock], shifts[locks.sign], shifts[pill], shifts[boost] = down, down, down, down
			shifts[board.root] = Vector2.new(away * (board.root.AbsoluteSize.X + size.X * 0.25), 0)
			shifts[menu.root] = Vector2.new(-away * (menu.root.AbsoluteSize.X + size.X * 0.25), 0)
			settle()
		end,
		selection = paintMode,
		-- The first arrival: the sign drops in `seconds` into the fall, the controls slide in `landed` seconds after it
		-- ends. nil, nil leaves everything at rest.
		intro = function(seconds: number?, landed: number?)
			local function back(t: number): number
				local u = math.clamp(t, 0, 1) - 1
				return 1 + 2.4 * u * u * u + 1.4 * u * u
			end
			local function away(start: number, length: number): number
				return if seconds then 1 - back(((landed or -1) - start) / length) else 0
			end
			local signAway = 0
			if seconds and seconds < 0.6 then
				local u = seconds / 0.6
				signAway = math.exp(-5.5 * u) * math.cos(9 * u)
			end
			local size = root.AbsoluteSize
			if signAway < 0 and size.Y < 465 then
				signAway *= 0.25 -- on a short screen a full bounce would cover the pet's balloons
			end
			-- Everything waits fully off its own side of the screen.
			local below = math.max(size.Y * 0.5, 230 * dockScale.Scale + 40)
			local function off(control: GuiObject, reach: number): number
				return math.max(size.X * 0.32, control.AbsoluteSize.X + reach)
			end
			shifts[logo] = Vector2.new(0, -signAway * (logo.Size.Y.Offset + 90))
			shifts[dock] = Vector2.new(0, away(0.45, 0.45) * below)
			shifts[locks.sign] = shifts[dock]
			shifts[board.root] = Vector2.new(away(0.55, 0.4) * off(board.root, 60), 0)
			shifts[menu.root] = Vector2.new(-away(0.55, 0.4) * off(menu.root, 60), 0)
			shifts[pill] = Vector2.new(-away(0.62, 0.4) * off(pill, 60), 0)
			shifts[boost] = Vector2.new(-away(0.62, 0.4) * off(boost, 260), 0)
			gearShift = Vector2.new(0, -away(0.62, 0.4) * 70)
			settle()
		end,
		update = function(profile: { [string]: any }, _info: { [string]: any })
			balance.Text = Screen.format(profile.feathers or 0)
			board.update(profile.ranked)
			seatBoard()
			paintMode()
		end,
		-- rowEnd: where the free part of the top row starts, after Roblox's own buttons and the gear.
		-- Returns the pet's middle, its scale and its way from the middle of the screen.
		layout = function(
			width: number,
			height: number,
			leftInset: number,
			rightInset: number,
			bottom: number,
			rowEnd: number,
			gearAt: Vector2,
			mascotBounds: Rect
		): (number, number, number)
			-- Screen.measure already reserves GetGuiInset() in SafeContent. Everything below is measured from the
			-- top of the screen and moved into SafeContent by `at`.
			local safe = parent.Parent
			local inset = if safe and safe:IsA("Frame") then safe.Position.Y.Offset else 0
			local total = height + inset
			local function at(x: number, y: number): UDim2
				return UDim2.fromOffset(math.round(x), math.round(y) - inset)
			end
			local usable = width - leftInset - rightInset
			local middle = width / 2
			local unit = math.min(width / (if width < total * 1.35 then 1350 else 1736), total / 906, 1.5)
			local upright = width < total -- Ranked stands above the panel, not beside it
			local small = math.min(width, total) < 560 -- phones
			local cell = if small then 2 else math.clamp(math.round(3.58 * unit), 3, 6)

			gearRest = UDim2.fromOffset(gearAt.X, gearAt.Y)

			-- The feathers, bottom left.
			local coinHeight = math.max(44, math.round(COIN.Y * unit))
			local coinWidth = math.round(COIN.X * coinHeight / COIN.Y)
			local coinY = total - coinHeight - (if upright then 7 elseif small then 9 else 12)
			place(pill, at(if upright then 8 elseif small then 10 else 16, coinY))
			sizeCoins(coinWidth, coinHeight)

			-- The friend boost: on top of the feathers, or beside them on an upright screen. A finger gets 44 px of it.
			local boostCells = if small then 2 else 3
			local boostWide = if small then Vector2.new(102, 36) else Vector2.new(180, 48)
			local boostX = if small then 12 else 21
			local boostY = coinY - boostWide.Y - (if small then 3 else 4)
			if upright then
				boostX = 8 + coinWidth + 8
				boostY = coinY + math.round((coinHeight - boostWide.Y) / 2)
			end
			local spare = math.max(0, 44 - boostWide.Y)
			boost.Size = UDim2.fromOffset(boostWide.X, boostWide.Y + spare)
			boostArt.Position = UDim2.fromOffset(0, if upright then spare // 2 else spare)
			drawBoost(boostWide, boostCells)
			place(boost, at(boostX, boostY - (if upright then spare // 2 else spare)))

			-- The panel. Logical dimensions are half the source pixels. Keep every button
			-- live and independently focusable at any display scale.
			local scaleUI = math.min(math.max(1, unit * 2), usable / 370)
			if upright and width < 600 then
				-- The lantern extends 49 logical pixels beyond the controls.
				scaleUI = math.min(1.35, usable / 393)
			elseif small then
				scaleUI = math.min(scaleUI, math.clamp(total / 468, 0.66, 1))
			end
			local menuX = if small then 12 else math.round(8.67 * cell)
			scaleUI = math.min(scaleUI, (middle - 4) / 198)

			-- Ranked takes the largest board that leaves the panel its room in the middle of the screen.
			local edge = if small or upright then 7 else 14
			local plan, art = RankBoard.CARD, cell
			local boardWide = plan.w
			local boardTop, boardH = 0, plan.h
			if not upright then
				local function widest(chosen: any, wide: number, size: number): number
					return (width - edge - (wide + chosen.reach) * size - 8 - middle) / 172
				end
				plan = if small then RankBoard.SMALL else RankBoard.FULL
				if not small then
					local least = 0.86 * scaleUI
					if widest(plan, plan.w, art) < least or plan.h * art > total - 80 then
						if art > 3 and widest(plan, plan.w, art - 1) >= least then
							art -= 1
						else
							plan = RankBoard.SMALL
						end
					end
				end
				boardWide = plan.w
				while boardWide > plan.w - 13 and widest(plan, boardWide, art) < scaleUI do
					boardWide -= 1
				end
				scaleUI = math.min(scaleUI, math.max(0.6, widest(plan, boardWide, art)))
				boardTop = math.max(64, math.round((total - plan.h * art) / 2))
				boardH = math.clamp((total - 8 - boardTop) // art, plan.h - 26, plan.h)
			end

			if not upright then
				-- The lantern on the panel's left keeps clear of the feathers.
				local room = math.floor(middle - 198 * scaleUI) - (if small then 10 else 16) - 6
				local least = math.round(RECTS.Balance[3] * coinHeight / COIN.Y)
				sizeCoins(math.max(least, math.min(coinWidth, room)), coinHeight)
			end

			local dockBottom = if upright
				then total - coinY + 28 * scaleUI
				else math.max(bottom, math.round(30 * scaleUI))
			local dockTop = total - dockBottom - TALL * scaleUI
			local panelTop = dockTop - 19 * scaleUI -- of its painted rim
			dockScale.Scale = scaleUI
			for _, tab in modeTabs do
				tab.layout(scaleUI)
			end
			soloTab.layout(scaleUI)
			multiTab.layout(scaleUI)
			dockUnit = (if small then 1.5 else cell) / scaleUI
			dock.Size = UDim2.fromOffset(298, TALL)
			place(dock, UDim2.new(0.5, 0, 1, -dockBottom))
			solo.Size = UDim2.new(1, 0, 0, 44)
			solo.Position = UDim2.fromOffset(0, 46)
			multi.Size = UDim2.new(1, 0, 0, 44)
			multi.Position = UDim2.fromOffset(0, 93)

			if upright then
				boardTop = math.round(panelTop - 6.5 * cell) - boardH * art
			end
			board.layout(plan, art, boardWide, boardH)
			boardRight = width - edge - boardWide * art
			boardY = math.round(boardTop) - inset
			seatBoard()

			-- The squares: beside the board, down to the feathers or the panel.
			local menuY = boardTop + (if upright then 17 elseif small then 12 else 10) * cell
			local room = (if upright then panelTop else boostY - spare) - 8 - menuY
			menu.layout(cell, math.floor((room + 5 * cell) / (SideMenu.STEP * cell)))
			place(menu.root, at(menuX, menuY))

			-- The hanging sign. Its board is painted from 0.3 of its height down, its ropes start 0.195 in from each side.
			local signWidth = if small
				then (if upright then width * 0.443 else math.clamp(total * 0.443, 135, 245))
				else math.max(174, unit * 600)
			signWidth = math.round(signWidth)
			local signHeight = math.round(signWidth * 280 / 600)
			local logoTop = 0
			if middle - signWidth / 2 < rowEnd - 4 then
				-- Its board hangs under the top row; the ropes may pass beside the gear.
				local clear = middle - 0.305 * signWidth >= rowEnd - 4
				logoTop = math.round(if clear then 58 - 0.3 * signHeight else 58)
			end
			place(logo, UDim2.new(0.5, 0, 0, logoTop - inset))
			logo.Size = UDim2.fromOffset(signWidth, signHeight)
			hangRopes(signWidth / 600, logoTop)

			-- The hatch sign sits on the panel, or on the row above it on an upright screen.
			local seatY = if upright then boardTop - 5.5 * cell - total else dockTop - total
			local seat, tall = locks.layout(0, seatY, scaleUI, math.min(usable - 8, 298 * scaleUI))
			place(locks.sign, seat)
			signTop = seat.Y.Offset - tall

			-- The pet stands in the middle, just over the panel, under the sign.
			local feet = if upright then boardTop - 11 * cell else panelTop - 10
			if games then
				feet = total + signTop - (if small then 3 else 14)
			end
			local head = logoTop + signHeight * 0.86 + 2
			local space = math.max(0, feet - head)
			local scale = math.min(
				if small then 0.9 else math.max(1.2, unit * 2),
				math.max(0, usable - 20) / mascotBounds.Width,
				space / mascotBounds.Height
			)
			local center = feet - inset - mascotBounds.Max.Y * scale
			eggTap.Position = UDim2.new(0.5, 0, 0, center + 8 * scale)
			eggTap.Size = UDim2.fromOffset(110 * scale, 120 * scale)
			syncGear()
			return center, scale, 0
		end,
	}
end

return Home
