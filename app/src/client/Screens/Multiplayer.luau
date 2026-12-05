--!strict
-- PLAY TOGETHER: full-screen multiplayer lobby over the scenery. ROOMS (create, join by code, quick join,
-- open public rooms busiest first) and LEADERBOARD tabs, plus a CREATE A ROOM view.
-- The server validates every action; the client only pre-checks input.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local RunSettings = require(Shared.RunSettings)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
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
	return frame
end

-- Section header over the scenery: crisp bold body font in coral. The blocky title font is
-- too thin at 15-16px once a dark text stroke is added, so headers stay stroke-free.
local function header(parent: Instance, value: string, props: { [string]: any }?): TextLabel
	local values: { [string]: any } = {
		Size = UDim2.new(1, 0, 0, 24),
		Font = Theme.BodyBold,
		MaxTextSize = 15,
		TextColor3 = Theme.LobbyCoral,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 1,
	}
	for key, v in (props or {}) :: { [string]: any } do
		values[key] = v
	end
	return text(parent, value, values)
end

function Multiplayer.open(parent: Instance, close: () -> (), context: Context): Frame
	local root = Screen.frame(parent, {
		Name = "Multiplayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.LobbyNavy,
		BackgroundTransparency = 0.45,
		Active = true,
		ZIndex = 50,
	})

	-- Top bar.
	local corner = Screen.frame(root, { Name = "TopLeft" })
	local pill = Screen.panel(
		corner,
		{ Size = UDim2.fromOffset(110, 44), BackgroundColor3 = Theme.LobbyNavy },
		Theme.LobbyCyan
	)
	Toolbar.symbol(pill, "Feather", Theme.Gold, UDim2.new(0, 18, 0.5, 0))
	text(pill, Screen.format((context.profile and context.profile.feathers) or 0), {
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -38, 1, 0),
		MaxTextSize = 14,
	})
	local shop = Screen.button(
		corner,
		"SHOP",
		context.shop,
		{ Position = UDim2.fromOffset(116, 0), Size = UDim2.fromOffset(70, 44) }
	)
	Screen.buttonColors(shop, Theme.LobbyCoral, Color3.new(1, 1, 1))
	local sound = Toolbar.control(root, "Sound", context.sound)
	sound.AnchorPoint = Vector2.new(1, 0)

	local column = Screen.frame(root, { Name = "Column", AnchorPoint = Vector2.new(0.5, 0) })
	local title = text(column, "PLAY TOGETHER", {
		Size = UDim2.new(1, 0, 0, 34),
		Font = Theme.Title,
		MaxTextSize = 30,
		TextColor3 = Theme.LobbyCoral,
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
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromScale(0.35, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.LobbyCoral,
		MaxTextSize = 12,
	})
	-- The Roblox username, so a friend can find the exact account in the room.
	text(nameBox, Players.LocalPlayer.Name, {
		Position = UDim2.fromScale(0.35, 0),
		Size = UDim2.new(0.65, -10, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Theme.Title,
		MaxTextSize = 16,
	})
	local tabRow = Screen.frame(main, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 44) })
	local roomsTab = Screen.button(tabRow, "ROOMS", function() end, { Name = "RoomsTab" })
	local boardTab = Screen.button(tabRow, "LEADERBOARD", function() end, { Name = "LeaderboardTab" })
	Screen.columns(tabRow, { roomsTab, boardTab }, 8)
	local body = Screen.scroll(main, UDim2.new(1, 0, 1, -104), UDim2.fromOffset(0, 104))
	Screen.stack(body, 2, 8)

	-- Create view.
	local create = Screen.frame(column, {
		Name = "Create",
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.new(1, 0, 1, -62),
		Visible = false,
	})
	local createScroll = Screen.scroll(create, UDim2.fromScale(1, 1))
	local createGap = 12
	Screen.stack(createScroll, 2, createGap)

	local tab = "rooms"
	local info = context.info
	local board = "altitude"

	local tabs: { [string]: TextButton } = { rooms = roomsTab, board = boardTab }
	local function paintTabs()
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
			local altitudeButton = Screen.button(switch, "TOP ALTITUDES", function()
				board = "altitude"
				renderBody()
			end, { Name = "TopAltitudes" })
			local rankedButton = Screen.button(switch, "RANKED TOP 100", function()
				board = "ranked"
				renderBody()
			end, { Name = "RankedTop" })
			Screen.columns(switch, { altitudeButton, rankedButton }, 8)
			local boardTabs: { [string]: TextButton } = { altitude = altitudeButton, ranked = rankedButton }
			for name, button in boardTabs do
				Screen.buttonColors(
					button,
					if board == name then Theme.LobbyCoral else Theme.LobbyNavy,
					Color3.new(1, 1, 1)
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
		primary(body, "CREATE A ROOM +", function()
			main.Visible, create.Visible = false, true
		end, { Name = "CreateRoom" })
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
		header(body, "OPEN ROOMS")
		local listed = 0
		for _, room in info.rooms or {} do
			listed += 1
			local row = card(body, { Size = UDim2.new(1, -4, 0, 54) })
			text(row, `{string.upper(room.host)}'S ROOM`, {
				Position = UDim2.fromOffset(10, 6),
				Size = UDim2.new(1, -200, 0, 22),
				Font = Theme.Title,
				TextXAlignment = Enum.TextXAlignment.Left,
				MaxTextSize = 15,
			})
			text(row, `{room.length} prompts · {room.seconds}s each`, {
				Position = UDim2.fromOffset(10, 28),
				Size = UDim2.new(1, -200, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.new(1, 1, 1),
				MaxTextSize = 12,
			})
			text(row, `{room.players}/{room.capacity} PLAYING`, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -100, 0, 0),
				Size = UDim2.fromOffset(96, 54),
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
			text(body, "No open rooms right now. Create one, or quick-join to start one.", {
				Size = UDim2.new(1, 0, 0, 40),
				TextWrapped = true,
				TextColor3 = Color3.new(1, 1, 1),
			})
		end
		local quick = Screen.button(
			body,
			"QUICK JOIN",
			context.quickJoin,
			{ Name = "QuickJoin", BackgroundColor3 = Theme.LobbyNavy }
		)
		Screen.accent(quick, Theme.LobbyCyan)
	end

	roomsTab.Activated:Connect(function()
		tab = "rooms"
		renderBody()
	end)
	boardTab.Activated:Connect(function()
		tab = "board"
		renderBody()
	end)

	-- CREATE A ROOM: prompt count, round timer, public or private.
	local length, seconds, private = 7, 25, false
	text(
		createScroll,
		"CREATE A ROOM",
		{ Size = UDim2.new(1, 0, 0, 28), Font = Theme.Title, MaxTextSize = 24 }
	)
	text(
		createScroll,
		"PROMPTS PER CLIMB",
		{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.LobbyCoral }
	)
	local lengthButtons: { [number]: TextButton } = {}
	for rowIndex = 0, 1 do
		local row = Screen.row(createScroll, 48)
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
		{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.LobbyCoral }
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
	secondsBadge.FontFace = Font.new(Font.fromEnum(Theme.Mono).Family, Enum.FontWeight.Bold)
	Ui.corner(stepSize / 2).Parent = secondsBadge
	Ui.stroke(Theme.LobbyCyan, 2).Parent = secondsBadge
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
	}, Theme.PromptEdge)
	local fill = Screen.frame(
		rail,
		{ Size = UDim2.fromScale(0.5, 1), BackgroundTransparency = 0, BackgroundColor3 = Theme.LobbyCyan }
	)
	local knob = Screen.panel(rail, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Color3.new(1, 1, 1),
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

	text(
		createScroll,
		"WHO CAN JOIN",
		{ TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.LobbyCoral }
	)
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
	Screen.button(createScroll, "◄ BACK TO ROOMS", function()
		main.Visible, create.Visible = true, false
	end, { Name = "BackToRooms", BackgroundColor3 = Theme.LobbyNavy })
	paintAccess()

	-- Bottom: back to the solo lobby.
	local solo = Screen.button(root, "◄ CLIMB SOLO", close, {
		Name = "ClimbSolo",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(240, 44),
		BackgroundColor3 = Theme.LobbyNavy,
	})

	local function layout()
		local size = root.AbsoluteSize
		if size.X <= 0 then
			return
		end
		local inset = GuiService:GetGuiInset()
		local top = math.max(inset.Y, 60) + 8
		corner.Position = UDim2.fromOffset(12, top)
		corner.Size = UDim2.fromOffset(186, 44)
		sound.Position = UDim2.new(1, -12, 0, top)
		local width = math.min(size.X - 24, 440)
		local narrow = size.X < 640
		column.Position = UDim2.new(0.5, 0, 0, top + (if narrow then 52 else 0))
		column.Size = UDim2.fromOffset(width, size.Y - top - (if narrow then 52 else 0) - 64)
		solo.Position = UDim2.new(0.5, 0, 1, -10)
		subtitle.Visible = not narrow
		title.Visible = true
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

	renderBody()
	refresher = function(latest)
		info = latest
		if main.Visible then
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
