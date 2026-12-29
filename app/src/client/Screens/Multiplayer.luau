--!strict
-- PLAY TOGETHER: full-screen multiplayer lobby over the scenery. ROOMS (create, join by code, quick join,
-- open public rooms busiest first) and LEADERBOARD tabs, plus a CREATE A ROOM view.
-- The server validates every action; the client only pre-checks input.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local RunSettings = require(Shared.RunSettings)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)
local Toolbar = require(script.Parent.Toolbar)
local RankedUi = require(script.Parent.RankedUi)
local Ranked = require(Shared.Ranked)

export type Context = {
	info: { [string]: any },
	profile: { [string]: any },
	lastCode: string?,
	quickJoin: () -> (),
	create: (length: number, seconds: number, private: boolean) -> (),
	joinCode: (string) -> (),
	joinRoom: (number) -> (),
	shop: () -> (),
	sound: () -> (),
	guest: boolean?, -- the starter egg is unopened: joining a friend only
}

local Multiplayer = {}
local refresher: ((info: { [string]: any }) -> ())? = nil

local function text(parent: Instance, value: string, props: { [string]: any }?): TextLabel
	local values: { [string]: any } = {
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Theme.Mono,
		MaxTextSize = 13,
	}
	for key, v in (props or {}) :: { [string]: any } do
		values[key] = v
	end
	local label = Screen.label(parent, value, values)
	-- Text-only contrast. A UIStroke here would draw a thin box around the label bounds,
	-- which is exactly what this screen must not have.
	label.TextStrokeColor3 = Color3.fromHex("#0D1320")
	label.TextStrokeTransparency = 0.55
	return label
end

local function primary(
	parent: Instance,
	value: string,
	action: () -> (),
	props: { [string]: any }?
): TextButton
	local values: { [string]: any } = { Size = UDim2.new(1, 0, 0, 50), Font = Theme.Title }
	for key, v in (props or {}) :: { [string]: any } do
		values[key] = v
	end
	local button = Screen.button(parent, value, action, values)
	Screen.buttonColors(button, Theme.LobbyCoral, Color3.new(1, 1, 1))
	return button
end

-- Soft rounded card over the scenery: a translucent navy fill, no outline and no divider.
local function card(parent: Instance, props: { [string]: any }?): Frame
	local frame = Screen.frame(parent, props)
	frame.BackgroundColor3 = Theme.LobbyNavy
	frame.BackgroundTransparency = if props and props.BackgroundTransparency ~= nil
		then props.BackgroundTransparency
		else 0.35
	Ui.corner(10).Parent = frame
	if Screen.skin then
		frame.BackgroundTransparency = 0
		Screen.dress(frame, "well")
	end
	return frame
end

-- Section header over the scenery: crisp bold body font in coral. The blocky title font is
-- too thin at 15-16px once a dark text stroke is added, so headers stay stroke-free.
local function header(parent: Instance, value: string, props: { [string]: any }?): TextLabel
	local values: { [string]: any } = {
		Size = UDim2.new(1, 0, 0, 24),
		Font = Theme.BodyBold,
		MaxTextSize = 15,
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 1,
	}
	for key, v in (props or {}) :: { [string]: any } do
		values[key] = v
	end
	return text(parent, value, values)
end

-- userId -> are they this player's friend. Each player on the server is asked about once.
local friends: { [number]: boolean } = {}
local function friendsHere(changed: () -> ())
	for _, other in Players:GetPlayers() do
		if other ~= Players.LocalPlayer and friends[other.UserId] == nil then
			friends[other.UserId] = false
			task.spawn(function()
				local ok, answer = pcall(function()
					return Players.LocalPlayer:IsFriendsWithAsync(other.UserId)
				end)
				if not ok then
					friends[other.UserId] = nil
				elseif answer then
					friends[other.UserId] = true
					changed()
				end
			end)
		end
	end
end

function Multiplayer.open(parent: Instance, close: () -> (), context: Context): Frame
	-- A player whose egg is unopened can join a friend, but not make or browse rooms yet.
	local guest = context.guest == true
	local headline = if guest then "JOIN A FRIEND" else "PLAY TOGETHER"
	local root = Screen.frame(parent, {
		Name = "Multiplayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.LobbyNavy,
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 50,
	})

	local dim = Screen.backdrop(root, Theme.LobbyNavy, 0.45)
	-- Top bar.
	local corner = Screen.frame(root, { Name = "TopLeft" })
	local pill = Screen.panel(
		corner,
		{ Size = UDim2.fromOffset(110, 44), BackgroundColor3 = Theme.LobbyNavy },
		Theme.LobbyCyan
	)
	Toolbar.symbol(pill, "Feather", Theme.Gold, UDim2.new(0, 18, 0.5, 0))
	local balance = text(pill, Screen.format((context.profile and context.profile.feathers) or 0), {
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -40, 1, 0),
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(255, 243, 220),
		MaxTextSize = 20,
	})
	Screen.singleLine(balance)
	local shop = Screen.button(
		corner,
		"SHOP",
		context.shop,
		{ Position = UDim2.fromOffset(116, 0), Size = UDim2.fromOffset(70, 44) }
	)
	Screen.buttonColors(shop, Theme.LobbyCoral, Color3.new(1, 1, 1))
	shop.Visible = not guest
	local sound = Toolbar.control(root, "Sound", context.sound)
	sound.AnchorPoint = Vector2.new(1, 0)

	-- One hanging board on big screens, one plate on phones.
	local frame = Screen.frame(root, {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.Slate,
		BackgroundTransparency = if Screen.skin then 0 else 1,
		Visible = Screen.skin ~= nil,
	})
	local nameSign, signText = Screen.sign(frame, headline, { MaxTextSize = 23 })
	local ropes = Screen.hang(frame, 56, 24)
	local column = Screen.frame(root, { Name = "Column", AnchorPoint = Vector2.new(0.5, 0) })
	local title = text(column, headline, {
		Size = UDim2.new(1, 0, 0, 34),
		Font = Theme.Title,
		MaxTextSize = 30,
		TextColor3 = if Screen.skin then Theme.Gold else Theme.LobbyCoral,
	})
	local subtitle = text(column, "Everyone answers the same prompt on the same clock.", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 18),
		MaxTextSize = 13,
		TextColor3 = Color3.new(1, 1, 1),
	})

	-- Main view: player name, tabs, rooms / leaderboard.
	local main = Screen.frame(
		column,
		{ Name = "Main", Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 1, -62) }
	)
	local nameBox = card(main, { Size = UDim2.new(1, 0, 0, 44) })
	text(nameBox, "PLAYING AS", {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.fromScale(0.35, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.LobbyCoral,
		MaxTextSize = 12,
	})
	-- The Roblox username, so a friend can find the exact account in the room.
	text(nameBox, Players.LocalPlayer.Name, {
		Position = UDim2.fromScale(0.35, 0),
		Size = UDim2.new(0.65, -16, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Theme.Title,
		MaxTextSize = 16,
	})
	local tabRow = Screen.frame(main, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 44) })
	local roomsTab = Screen.button(
		tabRow,
		"ROOMS",
		function() end,
		{ Name = "RoomsTab", Cue = "ui_tab_switch" }
	)
	local boardTab = Screen.button(
		tabRow,
		"LEADERBOARD",
		function() end,
		{ Name = "LeaderboardTab", Cue = "ui_tab_switch" }
	)
	Screen.columns(tabRow, { roomsTab, boardTab }, 8)
	local body = Screen.scroll(main, UDim2.new(1, 0, 1, -104), UDim2.fromOffset(0, 104))
	Screen.stack(body, 4, 8)

	-- Create view.
	local create = Screen.frame(column, {
		Name = "Create",
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.new(1, 0, 1, -62),
		Visible = false,
	})
	local createScroll = Screen.scroll(create, UDim2.fromScale(1, 1))
	local createGap = 12
	local stack = Screen.stack(createScroll, 4, createGap)
	local scrollTrack = Screen.frame(create, {
		Position = UDim2.new(1, -14, 0, 4),
		Size = UDim2.new(0, 7, 1, -40),
		BackgroundColor3 = Theme.LobbyNavy,
		BackgroundTransparency = 0.15,
	})
	local thumb =
		Screen.frame(scrollTrack, { BackgroundColor3 = Theme.LobbyCyan, BackgroundTransparency = 0 })
	local arrow = text(create, "▼", {
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(26, 26),
		TextColor3 = Theme.LobbyCyan,
		MaxTextSize = 22,
		TextStrokeTransparency = 0,
	})
	local function scrollCue()
		local viewport = createScroll.AbsoluteWindowSize.Y
		local canvas = createScroll.AbsoluteCanvasSize.Y
		local limit = math.max(0, canvas - viewport)
		local h = math.max(0, scrollTrack.AbsoluteSize.Y)
		local span = math.min(h, math.max(24, h * viewport / math.max(1, canvas)))
		local fraction = math.clamp(createScroll.CanvasPosition.Y / math.max(1, limit), 0, 1)
		thumb.Size = UDim2.new(1, 0, 0, span)
		thumb.Position = UDim2.fromOffset(0, fraction * (h - span))
		arrow.Visible = scrollTrack.Visible and limit > 1
		arrow.Text = if fraction >= 0.995 then "▲" else "▼"
	end
	for _, prop in { "CanvasPosition", "AbsoluteWindowSize", "AbsoluteCanvasSize" } do
		createScroll:GetPropertyChangedSignal(prop):Connect(scrollCue)
	end
	scrollTrack:GetPropertyChangedSignal("AbsoluteSize"):Connect(scrollCue)
	local bob = game:GetService("RunService").RenderStepped:Connect(function()
		if create.Visible and arrow.Visible then
			local y = if Screen.reduceMotion or arrow.Text == "▲"
				then 4
				else 4 + math.round(3 * math.sin(os.clock() * 4))
			local pos = UDim2.new(1, 2, 1, -y)
			if arrow.Position ~= pos then
				arrow.Position = pos
			end
		end
	end)
	root.Destroying:Once(function()
		bob:Disconnect()
	end)

	local shortcuts = Screen.horizontal(column, UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, 52))
	shortcuts.Name = "RoomNavigation"
	local compact = false
	local tab = if guest then "code" else "rooms"
	local info = context.info
	local board = "altitude"

	local tabs: { [string]: TextButton } = { rooms = roomsTab, board = boardTab }
	local destinations = {
		{ "rooms", "ROOMS" },
		{ "create", "CREATE" },
		{ "code", "JOIN CODE" },
		{ "altitude", "LEADERBOARD" },
		{ "ranked", "RANKED TOP 100" },
	}
	if guest then
		destinations = { { "code", "JOIN CODE" }, { "rooms", "FRIENDS' ROOMS" } }
	end
	local navigation: { [string]: TextButton } = {}
	local function paintTabs()
		title.Text = if compact and create.Visible then "CREATE A ROOM" else headline
		signText.Text = if create.Visible then "CREATE A ROOM" else headline
		local active = if create.Visible then "create" elseif tab == "board" then board else tab
		for name, button in navigation do
			Screen.buttonColors(
				button,
				if name == active then Theme.LobbyCyan else Theme.LobbyNavy,
				if name == active then Theme.LobbyNavy else Theme.InkOnDark
			)
		end
		for name, button in tabs do
			Screen.buttonColors(
				button,
				if tab == name then Theme.LobbyCyan else Theme.LobbyNavy,
				if tab == name then Theme.LobbyNavy else Theme.InkOnDark
			)
		end
	end

	local renderBody: () -> ()
	function renderBody()
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		paintTabs()
		if tab == "board" then
			local switch = Screen.row(body, 44)
			switch.Visible = not compact
			if compact then
				header(body, if board == "ranked" then "RANKED TOP 100" else "TOP ALTITUDES")
			end
			local altitudeButton = Screen.button(switch, "TOP ALTITUDES", function()
				board = "altitude"
				renderBody()
			end, { Name = "TopAltitudes", Cue = "ui_tab_switch" })
			local rankedButton = Screen.button(switch, "RANKED TOP 100", function()
				board = "ranked"
				renderBody()
			end, { Name = "RankedTop", Cue = "ui_tab_switch" })
			Screen.columns(switch, { altitudeButton, rankedButton }, 8)
			local boardTabs: { [string]: TextButton } = { altitude = altitudeButton, ranked = rankedButton }
			for name, button in boardTabs do
				Screen.buttonColors(
					button,
					if board == name then Theme.LobbyCyan else Theme.LobbyNavy,
					if board == name then Theme.LobbyNavy else Theme.InkOnDark
				)
			end
			local rows = ((info.boards or {}) :: any)[board] or {}
			for rank, entry in rows do
				local mine = entry.userId == Players.LocalPlayer.UserId
				local row = card(
					body,
					{ Size = UDim2.new(1, -4, 0, 40), BackgroundTransparency = if mine then 0.1 else 0.35 }
				)
				row.Name = "Row" .. rank
				text(row, tostring(rank), { Size = UDim2.fromOffset(40, 40), TextColor3 = Theme.LobbyCoral })
				local nameLeft = 42
				if board == "ranked" then
					RankedUi.emblem(row, Ranked.tierIndex(entry.value), 33).Position = UDim2.fromOffset(42, 4)
					nameLeft = 80
				end
				text(row, tostring(entry.name), {
					Position = UDim2.fromOffset(nameLeft, 0),
					Size = UDim2.new(1, -nameLeft - 128, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Left,
					Font = Theme.BodyBold,
					MaxTextSize = 16,
					TextColor3 = if mine then Theme.Gold else Color3.new(1, 1, 1),
				})
				text(
					row,
					if board == "ranked"
						then `{Screen.format(entry.value)} RP`
						else `{Screen.format(entry.value)} m`,
					{
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -8, 0, 0),
						Size = UDim2.fromOffset(118, 40),
					}
				)
			end
			if #rows == 0 then
				text(
					body,
					if board == "ranked"
						then "No ranked matches this season yet."
						else "No best altitudes yet.",
					{ Size = UDim2.new(1, 0, 0, 44) }
				)
			end
			return
		end
		if not compact and not guest then
			local open = primary(body, "CREATE A ROOM", function()
				main.Visible, create.Visible = false, true
				paintTabs()
			end, { Name = "CreateRoom", Size = UDim2.new(1, 0, 0, 58) })
			Toolbar.mark(open, "plus")
		end
		if not compact or tab == "code" then
			header(body, "JOIN A PRIVATE ROOM")
			local codeRow = Screen.row(body, 50)
			local input = Ui.make("TextBox", {
				Name = "CodeInput",
				Parent = codeRow,
				Size = UDim2.new(1, -96, 1, 0),
				BackgroundColor3 = Theme.LobbyNavy,
				BorderSizePixel = 0,
				TextColor3 = Color3.new(1, 1, 1),
				PlaceholderText = "6-digit code",
				PlaceholderColor3 = Theme.MutedOnDark,
				Text = "",
				TextSize = 20,
				Font = Theme.Mono,
				ClearTextOnFocus = false,
			}) :: TextBox
			Ui.corner(8).Parent = input
			Ui.stroke(Theme.LobbyCyan, 2).Parent = input
			Screen.dress(input, "well", { edge = "#5ce1e6" })
			local problem =
				text(body, "", { TextColor3 = Theme.Danger, TextXAlignment = Enum.TextXAlignment.Left })
			input:GetPropertyChangedSignal("Text"):Connect(function()
				local digits = input.Text:gsub("%D", ""):sub(1, 6)
				if digits ~= input.Text then
					input.Text = digits
				end
				problem.Text = ""
			end)
			local join = Screen.button(codeRow, "JOIN", function()
				if #input.Text ~= 6 then
					problem.Text = "Enter all six digits."
					Sounds.play("party_code_bad")
					return
				end
				context.joinCode(input.Text)
			end, {
				Name = "JoinCode",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, 88, 1, 0),
			})
			Screen.buttonColors(join, Theme.LobbyCyan, Theme.LobbyNavy)
			if context.lastCode then
				text(
					body,
					`Your last private code: {context.lastCode}`,
					{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1) }
				)
			end
			if compact then
				return
			end
		end
		header(body, if guest then "FRIENDS' ROOMS" else "OPEN ROOMS")
		local listed = 0
		for _, room in info.rooms or {} do
			if guest then
				local known = false
				for _, userId in room.members or {} do
					known = known or friends[userId] == true
				end
				if not known then
					continue
				end
			end
			listed += 1
			local row = card(body, { Size = UDim2.new(1, -4, 0, 78) })
			text(row, `{string.upper(room.host)}'S ROOM`, {
				Position = UDim2.fromOffset(10, 6),
				Size = UDim2.new(1, -112, 0, 22),
				Font = Theme.Title,
				TextXAlignment = Enum.TextXAlignment.Left,
				MaxTextSize = 15,
			})
			text(row, `{room.length} prompts · {room.seconds}s each`, {
				Position = UDim2.fromOffset(10, 28),
				Size = UDim2.new(1, -112, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.new(1, 1, 1),
				MaxTextSize = 12,
			})
			text(row, `{room.players}/{room.capacity} PLAYING`, {
				Position = UDim2.fromOffset(10, 49),
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, -112, 0, 20),
				TextColor3 = Theme.LobbyCoral,
				MaxTextSize = 12,
			})
			local roomId = room.id
			local enter = Screen.button(row, "JOIN ►", function()
				context.joinRoom(roomId)
			end, {
				Name = "Join" .. roomId,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -6, 0.5, 0),
				Size = UDim2.fromOffset(88, 44),
			})
			Screen.buttonColors(enter, Theme.LobbyCoral, Color3.new(1, 1, 1))
		end
		if listed == 0 then
			text(
				body,
				if guest
					then "No friend is in a room right now. Ask them for their room code."
					else "No open rooms right now. Create one, or quick-join to start one.",
				{
					Size = UDim2.new(1, 0, 0, 40),
					TextWrapped = true,
					TextColor3 = Color3.new(1, 1, 1),
				}
			)
		end
		if guest then
			return
		end
		local quick = Screen.button(
			body,
			"QUICK JOIN",
			context.quickJoin,
			{ Name = "QuickJoin", BackgroundColor3 = Theme.LobbyNavy }
		)
		Screen.accent(quick, Theme.LobbyCyan)
		Toolbar.mark(quick, "bolt", 2)
	end

	local function navigate(destination: string)
		create.Visible = destination == "create"
		main.Visible = not create.Visible
		if create.Visible then
			createScroll.CanvasPosition = Vector2.zero
			paintTabs()
			return
		end
		if destination == "ranked" or destination == "altitude" then
			tab, board = "board", destination
		else
			tab = destination
		end
		body.CanvasPosition = Vector2.zero
		renderBody()
	end
	for _, entry in destinations do
		local key = entry[1]
		navigation[key] = Screen.button(shortcuts, entry[2], function()
			navigate(key)
		end, { Name = key .. "Tab", Cue = "ui_tab_switch" })
	end

	roomsTab.Activated:Connect(function()
		tab = "rooms"
		body.CanvasPosition = Vector2.zero
		renderBody()
	end)
	boardTab.Activated:Connect(function()
		tab = "board"
		body.CanvasPosition = Vector2.zero
		renderBody()
	end)

	-- CREATE A ROOM: prompt count, round timer, public or private.
	local length, seconds, private = 7, 25, false
	local createTitle: TextLabel = text(
		createScroll,
		"CREATE A ROOM",
		{ Size = UDim2.new(1, 0, 0, 28), Font = Theme.Title, MaxTextSize = 24 }
	)
	text(
		createScroll,
		"PROMPTS PER CLIMB",
		{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Gold }
	)
	local lengthButtons: { [number]: TextButton } = {}
	local promptRows = {}
	for rowIndex = 0, 1 do
		local row = Screen.row(createScroll, 48)
		table.insert(promptRows, row)
		local children: { GuiObject } = {}
		for i = 1, 3 do
			local value = RunSettings.RoomLengths[rowIndex * 3 + i]
			local button = Screen.button(row, `{value}`, function()
				length = value
				for v, b in lengthButtons do
					Screen.buttonColors(
						b,
						if v == length then Theme.LobbyCyan else Theme.LobbyNavy,
						if v == length then Theme.LobbyNavy else Theme.InkOnDark
					)
				end
			end, { Name = `Prompts{value}`, Font = Theme.Title })
			lengthButtons[value] = button
			table.insert(children, button)
		end
		Screen.columns(row, children, createGap)
	end
	for v, b in lengthButtons do
		Screen.buttonColors(
			b,
			if v == length then Theme.LobbyCyan else Theme.LobbyNavy,
			if v == length then Theme.LobbyNavy else Theme.InkOnDark
		)
	end

	text(
		createScroll,
		"SECONDS PER PROMPT",
		{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Gold }
	)
	local stepSize, badgeWidth = 44, 64
	local sliderRow = Screen.row(createScroll, stepSize)
	local minus = Screen.button(
		sliderRow,
		"−",
		function() end,
		{ Name = "Less", Size = UDim2.fromOffset(stepSize, stepSize), BackgroundColor3 = Theme.LobbyNavy }
	)
	local plusRight = badgeWidth + createGap
	local plus = Screen.button(sliderRow, "+", function() end, {
		Name = "More",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -plusRight, 0, 0),
		Size = UDim2.fromOffset(stepSize, stepSize),
		BackgroundColor3 = Theme.LobbyNavy,
	})
	local secondsBadge = Screen.label(sliderRow, `{seconds}s`, {
		Name = "SecondsBadge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(badgeWidth, stepSize),
		BackgroundColor3 = Theme.LobbyNavy,
		BackgroundTransparency = 0,
		TextColor3 = Theme.LobbyCyan,
		TextWrapped = false,
		MaxTextSize = 20,
	})
	secondsBadge.TextScaled = false
	secondsBadge.TextWrapped = false
	secondsBadge.TextSize = 18
	secondsBadge.FontFace = Font.new(Font.fromEnum(Theme.Mono).Family, Enum.FontWeight.Bold)
	Ui.corner(stepSize / 2).Parent = secondsBadge
	Ui.stroke(Theme.LobbyCyan, 2).Parent = secondsBadge
	Screen.dress(secondsBadge, "well", { edge = "#5ce1e6" })
	local trackLeft = stepSize + createGap
	local trackRight = plusRight + stepSize + createGap
	local track = Screen.frame(sliderRow, {
		Name = "Track",
		Position = UDim2.fromOffset(trackLeft, 0),
		Size = UDim2.new(1, -trackLeft - trackRight, 1, 0),
		Active = true,
	})
	local rail = Screen.panel(track, {
		Position = UDim2.new(0, 0, 0.5, -5),
		Size = UDim2.new(1, 0, 0, 10),
		BackgroundColor3 = Theme.LobbyNavy,
		Skin = false,
	}, Theme.PromptEdge)
	local fill = Screen.frame(
		rail,
		{ Size = UDim2.fromScale(0.5, 1), BackgroundTransparency = 0, BackgroundColor3 = Theme.LobbyCyan }
	)
	local knob = Screen.panel(rail, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Skin = false,
	}, Theme.LobbyNavy)
	local start: TextButton
	local function setSeconds(value: number)
		seconds = math.clamp(math.round(value), RunSettings.MinSeconds, RunSettings.MaxSeconds)
		secondsBadge.Text = `{seconds}s`
		local t = (seconds - RunSettings.MinSeconds) / (RunSettings.MaxSeconds - RunSettings.MinSeconds)
		fill.Size = UDim2.fromScale(t, 1)
		knob.Position = UDim2.fromScale(t, 0.5)
		if start then
			start.Text = `OPEN {if private then "PRIVATE" else "PUBLIC"} ROOM · {seconds}s`
		end
	end
	minus.Activated:Connect(function()
		setSeconds(seconds - 5)
	end)
	plus.Activated:Connect(function()
		setSeconds(seconds + 5)
	end)
	local dragInput: InputObject? = nil
	local dragStateConnection: RBXScriptConnection? = nil
	local function endDrag()
		dragInput = nil
		if dragStateConnection then
			dragStateConnection:Disconnect()
			dragStateConnection = nil
		end
	end
	local function fromX(x: number)
		local t = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		setSeconds(RunSettings.MinSeconds + t * (RunSettings.MaxSeconds - RunSettings.MinSeconds))
	end
	track.InputBegan:Connect(function(input)
		if
			not dragInput
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragInput = input
			dragStateConnection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				local state = input.UserInputState
				if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					endDrag()
				end
			end)
			fromX(input.Position.X)
		end
	end)
	local moveConnection = UserInputService.InputChanged:Connect(function(input: InputObject)
		local activeInput = dragInput
		if not activeInput then
			return
		end
		local matching = if activeInput.UserInputType == Enum.UserInputType.Touch
			then input == activeInput
			else input.UserInputType == Enum.UserInputType.MouseMovement
		if matching then
			fromX(input.Position.X)
		end
	end)
	root.Destroying:Once(function()
		moveConnection:Disconnect()
		endDrag()
	end)

	text(createScroll, "WHO CAN JOIN", { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Gold })
	local accessRow = Screen.row(createScroll, 48)
	local publicButton = Screen.button(accessRow, "PUBLIC", function() end, { Name = "Public" })
	local privateButton = Screen.button(accessRow, "PRIVATE", function() end, { Name = "Private" })
	Screen.columns(accessRow, { publicButton, privateButton }, createGap)
	local function paintAccess()
		Screen.buttonColors(
			publicButton,
			if private then Theme.LobbyNavy else Theme.LobbyCyan,
			if private then Theme.InkOnDark else Theme.LobbyNavy
		)
		Screen.buttonColors(
			privateButton,
			if private then Theme.LobbyCyan else Theme.LobbyNavy,
			if private then Theme.LobbyNavy else Theme.InkOnDark
		)
		setSeconds(seconds)
	end
	publicButton.Activated:Connect(function()
		private = false
		paintAccess()
	end)
	privateButton.Activated:Connect(function()
		private = true
		paintAccess()
	end)
	text(createScroll, `Up to {Config.PartyCapacity} players. Private rooms get a six-digit code.`, {
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.new(1, 1, 1),
	})
	start = primary(createScroll, "", function()
		context.create(length, seconds, private)
	end, { Name = "OpenRoom" })
	local backRooms = Screen.button(
		createScroll,
		if Screen.skin then "BACK TO ROOMS" else "◄ BACK TO ROOMS",
		function()
			navigate("rooms")
		end,
		{ Name = "BackToRooms", BackgroundColor3 = Theme.LobbyNavy, Cue = "ui_back_close" }
	)
	Toolbar.mark(backRooms, "back", 2)
	paintAccess()

	-- Bottom: back to the solo lobby.
	local solo = Screen.button(root, if Screen.skin then "CLIMB SOLO" else "◄ CLIMB SOLO", close, {
		Name = "ClimbSolo",
		Cue = "ui_back_close",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(240, 44),
		BackgroundColor3 = Theme.LobbyNavy,
		ZIndex = 3,
	})
	Toolbar.mark(solo, "back", 2)

	local function layout()
		local size = root.AbsoluteSize
		if size.X <= 0 then
			return
		end
		local short = size.Y < 480
		local previous = compact
		compact = short or UserInputService.TouchEnabled
		dim.BackgroundTransparency = if short or size.X < 640 then 0.25 else 0.45
		local narrow = size.X < 830
		local editing = compact and tab == "code" and Screen.keyboardHeight > 0
		local top = if editing or compact then 2 else 8
		corner.Visible, sound.Visible, title.Visible = not editing, not editing, not editing
		-- On a short screen the title stands beside the feathers.
		local coins = if short then 110 else 144
		corner.Position, corner.Size = UDim2.fromOffset(12, top), UDim2.fromOffset(coins + 76, 44)
		pill.Size, shop.Position = UDim2.fromOffset(coins, 44), UDim2.fromOffset(coins + 6, 0)
		local m = Screen.measure(root:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui)
		sound.Position = if compact and m.free >= 48
			then UDim2.fromOffset(m.barEnd, m.barY - m.top)
			else UDim2.new(1, -12, 0, top)
		Screen.slim(sound, compact, 4)
		stack.Padding = UDim.new(0, if compact then 2 else createGap)
		createTitle.Visible = not compact
		title.Text = if compact and create.Visible then "CREATE A ROOM" else headline
		scrollTrack.Visible = compact
		local thickness = if compact then 6 else 10
		rail.Position = UDim2.new(0, 0, 0.5, -thickness / 2)
		rail.Size = UDim2.new(1, 0, 0, thickness)
		local knobSize = if compact then 18 else 22
		knob.Size = UDim2.fromOffset(knobSize, knobSize)
		secondsBadge.Size = UDim2.fromOffset(badgeWidth, if compact then 32 else stepSize)
		secondsBadge.Position = UDim2.new(1, 0, 0, if compact then 6 else 0)
		createScroll.Size = UDim2.new(1, if compact then -28 else 0, 1, 0)
		createScroll.ScrollBarThickness = if compact then 0 else 4
		local single = compact and size.X >= 420
		promptRows[2].Visible = not single
		for i, row in promptRows do
			row.Size = UDim2.new(1, 0, 0, if compact then 44 else 48)
			if not single or i == 1 then
				local buttons: { GuiObject } = {}
				for j = 1, (if single then 6 else 3) do
					local b = lengthButtons[RunSettings.RoomLengths[(i - 1) * 3 + j]]
					Screen.slim(b, compact, 7)
					table.insert(buttons, b)
				end
				Screen.columns(row, buttons, if compact then 6 else createGap)
			end
		end
		for _, b in { publicButton, privateButton, minus, plus, start, backRooms, solo, shop } do
			Screen.slim(b, compact, 6)
		end

		solo.Size = UDim2.fromOffset(if compact then 184 else 240, 44)
		scrollCue()
		local width = math.min(size.X - 24, if compact then 668 else 440)
		if guest and compact and size.X - 232 >= 420 then
			-- JOIN sits at the right edge: keep it clear of Roblox's Captures toolbar (116 px in, see AltitudeBar).
			width = math.min(width, size.X - 232)
		end
		local offset = if (narrow or compact) and not short and not editing then 52 else 0
		local heading = if editing then 0 elseif short then 44 elseif narrow then 42 else 62
		shortcuts.Visible = compact
		tabRow.Visible = not compact and not guest
		shortcuts.Position = UDim2.fromOffset(0, heading)
		local cell = math.max(106, math.floor((width - (if Screen.skin then 52 else 40)) / #destinations))
		for i, entry in destinations do
			local button = navigation[entry[1]]
			button.Position = UDim2.fromOffset(4 + (i - 1) * (cell + 8), 4)
			button.Size = UDim2.fromOffset(cell, 44)
			Screen.slim(button, true, 6)
		end
		if compact then
			heading += 52
		end
		column.Position = UDim2.new(0.5, 0, 0, top + offset)
		column.Size = UDim2.fromOffset(width, size.Y - top - offset - (if compact then 49 else 64))
		solo.Position = UDim2.new(0.5, 0, 1, if compact then -2 else -10)
		subtitle.Visible = not editing and not narrow and not short
		title.AnchorPoint = Vector2.new(0.5, 0)
		title.Position = UDim2.new(0.5, if short then 70 else 0, 0, if short then 5 else 0)
		title.Size = UDim2.fromOffset(if short then math.min(width, size.X - 280) else width, 34)
		for _, view in { main, create } do
			view.Position = UDim2.fromOffset(0, heading)
			view.Size = UDim2.new(1, 0, 1, -heading)
		end
		nameBox.Visible = not compact
		tabRow.Position = UDim2.fromOffset(0, if short then 0 else 52)
		local listTop = if compact then 0 elseif guest then 52 else 104
		body.Position = UDim2.fromOffset(0, listTop)
		body.Size = UDim2.new(1, 0, 1, -listTop)
		if Screen.skin then
			local cell = Screen.cell()
			nameSign.Visible = not compact
			for _, rope in ropes do
				rope.Visible = not compact
			end
			if compact then
				-- A thin plate under the tabs and the list.
				local plateTop = top + offset + math.max(0, heading - 52) - 1
				Screen.dress(frame, "plate", { deco = 0, seed = 5 })
				frame.Position = UDim2.new(0.5, 0, 0, plateTop)
				frame.Size = UDim2.fromOffset(width + 12, size.Y - plateTop - 47)
				for _, view in { shortcuts, main, create } do
					view.Position += UDim2.fromOffset(6, 3)
					view.Size -= UDim2.fromOffset(12, if view == shortcuts then 0 else 9)
				end
			else
				local beam = 8 * cell
				local signH = if cell == 3 then 46 else 32
				local down = if size.X < 950 then 52 else 0
				local boxTop = top + down + beam // 2 + signH // 2 + cell - 4
				local boxFloor = size.Y - beam // 2 - 26 - 2 * cell
				local wide = math.min(size.X - 2 * beam - 8, 492)
				Screen.dress(frame, "board", {})
				frame.Position = UDim2.new(0.5, 0, 0, boxTop)
				frame.Size = UDim2.fromOffset(wide, boxFloor - boxTop)
				nameSign.Position = UDim2.new(0.5, 0, 0, -beam // 2)
				nameSign.Size = UDim2.fromOffset(math.min(wide - 60, 336), signH)
				solo.Size = UDim2.fromOffset(240, 52)
				solo.Position = UDim2.new(0.5, 0, 0, boxFloor + beam // 2 + 26)
				-- Everything else between the posts, clear of the sign above and the button below.
				local head = signH // 2 - beam // 2 + cell + 2
				column.Position = UDim2.new(0.5, 0, 0, boxTop + head)
				column.Size =
					UDim2.fromOffset(wide - 12 * cell, boxFloor - boxTop - head - (26 - beam // 2 + cell + 4))
				title.Visible, createTitle.Visible, subtitle.Visible = false, false, true
				subtitle.Position = UDim2.fromOffset(0, 2)
				for _, view in { main, create } do
					view.Position = UDim2.fromOffset(0, 26)
					view.Size = UDim2.new(1, 0, 1, -26)
				end
			end
		end
		if previous ~= compact and #body:GetChildren() > 2 then
			if not compact and tab == "code" then
				tab = "rooms"
			end
			renderBody()
		end
	end
	local keyboardConnection = parent:GetAttributeChangedSignal("KeyboardHeight"):Connect(layout)
	root.Destroying:Once(function()
		keyboardConnection:Disconnect()
	end)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

	renderBody()
	if guest then
		friendsHere(function()
			if root.Parent and refresher then
				refresher(info)
			end
		end)
	end
	refresher = function(latest)
		info = latest
		if guest then
			friendsHere(function()
				if root.Parent and refresher then
					refresher(info)
				end
			end)
		end
		if main.Visible and (tab ~= "code" or not compact) and not UserInputService:GetFocusedTextBox() then
			renderBody()
		end
	end
	root.Destroying:Once(function()
		refresher = nil
	end)
	return root
end

function Multiplayer.refresh(info: { [string]: any })
	if refresher then
		refresher(info)
	end
end

return Multiplayer
