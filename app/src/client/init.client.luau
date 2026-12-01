--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local RunSettings = require(Shared.RunSettings)
local Theme = require(Shared.Theme)
local AltitudeBar = require(script.AltitudeBar)
local Mascot = require(script.Mascot)
local Preview = require(script.Preview)
local Screen = require(script.Screen)
local Shop = require(script.Shop)
local Sounds = require(script.Sounds)
local Home = require(script.Screens.Home)
local Hud = require(script.Screens.Hud)
local Info = require(script.Screens.Info)
local Multiplayer = require(script.Screens.Multiplayer)
local Pause = require(script.Screens.Pause)
local Reveal = require(script.Screens.Reveal)
local Results = require(script.Screens.Results)
local Round = require(script.Screens.Round)
local Settings = require(script.Screens.Settings)
local Setup = require(script.Screens.Setup)
local Waiting = require(script.Screens.Waiting)
local RankedUi = require(script.Screens.RankedUi)
local World = require(script.World)
local Ui = require(script.Ui)
local EmoteBar = require(script.EmoteBar)
local RoomPanel = require(script.RoomPanel)

local player = Players.LocalPlayer
local gui = Ui.make("ScreenGui", {
	Name = "NoillirkGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
}) :: ScreenGui
local scene = Screen.frame(gui, { Name = "Scene", Size = UDim2.fromScale(1, 1) })
local mascotLayer = Screen.frame(gui, { Name = "MascotLayer", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
local phaseLayer = Screen.frame(gui, { Name = "CurrentScreen", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
local hudLayer = Screen.frame(gui, { Name = "Controls", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
local overlays = Screen.frame(gui, { Name = "Overlays", Size = UDim2.fromScale(1, 1), ZIndex = 5 })

local selection = RunSettings.defaults()
local preferences: Settings.Values = { sfx = true, reduceMotion = false, tradeRequests = false }
local profile: { [string]: any } = {}
local info: { [string]: any } = {}
local phase, room, promptId = "Home", 0, ""
local leaving = false
local score, targetAltitude, balloons = 0, 0, 3
local roundNumber, roundTotal, lastTier = 0, 0, nil :: string?
local tierHistory: { string } = {}
local revealedHistory: { string } = {}
local revealToken = 0
local mascotScale = 1
-- Vertical stage line the mascot holds from the prompt card through the reveal (no jump between beats).
local stageCenter: number? = nil
local modal: Frame? = nil
local lastCode: string? = nil
local applySelection: (RunSettings.Settings) -> ()
local dailySelected = false
local toggleSound: () -> ()
local paused = false
local refreshInventory: (({ [string]: any }) -> ())? = nil
local refreshSettings: (() -> ())? = nil
local roundView: typeof(Round.create(phaseLayer, {}, function() end, function()
	return true
end))? = nil
local revealView: typeof(Reveal.create(phaseLayer, {}))? = nil
local hud: typeof(Hud.create(hudLayer, function() end, function() end))? = nil
local waitingUpdate: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}
local climbConnections: { RBXScriptConnection } = {}
local layout: () -> ()

local function observe(connection: RBXScriptConnection)
	table.insert(connections, connection)
end

local function join(kind: string, selected: RunSettings.Settings)
	Remotes.Join:FireServer(kind, selected)
end

-- Click-again toggles: the key of the modal a trigger opened, and a see-through catcher placed
-- over that trigger inside the modal's shade (under its panel) so pressing it again closes.
local openKey: string? = nil
local claimShown: string? = nil -- season whose SEASON REWARDS CLAIMED! modal is already up
local pendingRankedTab = false -- reopen PLAY MULTIPLAYER on RANKED once Home arrives
local catcher: TextButton? = nil

local function closeModal()
	if modal then
		modal:Destroy()
		modal = nil
	end
	if catcher then
		catcher:Destroy()
		catcher = nil
	end
	openKey = nil
	refreshInventory, refreshSettings = nil, nil
	Shop.close()
	phaseLayer.Interactable, hudLayer.Interactable = true, true
	phaseLayer.Visible, mascotLayer.Visible, hudLayer.Visible = true, true, true
end

local function startOverlay()
	closeModal()
	phaseLayer.Interactable, hudLayer.Interactable = false, false
end

local function resume()
	paused = false
	closeModal()
	if roundView then
		roundView.focus()
	end
end

local function openSetup()
	startOverlay()
	modal = Setup.open(overlays, selection, profile.bestAltitude or 0, closeModal, function(selected)
		applySelection(selected)
		closeModal()
		join("Solo", selected)
	end)
end

-- BEGIN ASCENT: Daily starts (or resumes) today's run directly; Classic opens the solo setup. Ranked is
-- only reachable from PLAY MULTIPLAYER.
local function beginAscent()
	if dailySelected then
		join("Daily", { scoring = "Crowd", length = 7, topic = "All" })
	else
		openSetup()
	end
end

local function openShop(tab: string?)
	startOverlay()
	if roundView then
		roundView.releaseFocus()
	end
	Shop.open(tab, if phase == "Round" then { roomId = room, promptId = promptId } else nil)
end

local rankedQueue: { since: number }? = nil
local multiContext: Multiplayer.Context? = nil
local function openMultiplayer(tab: string?)
	startOverlay()
	local context: Multiplayer.Context
	context = {
		tab = tab,
		queue = rankedQueue,
		info = info,
		profile = profile,
		lastCode = lastCode,
		quickJoin = function()
			join(
				"Party",
				{ scoring = selection.scoring, topic = selection.topic, length = Config.SkyClimbRounds }
			)
		end,
		create = function(length: number, seconds: number, private: boolean)
			join(if private then "Private" else "Public", {
				scoring = selection.scoring,
				topic = selection.topic,
				length = length,
				seconds = seconds,
			})
		end,
		joinCode = function(code: string)
			Remotes.JoinCode:FireServer(code)
		end,
		joinRoom = function(id: number)
			Remotes.JoinRoom:FireServer(id)
		end,
		findMatch = function()
			Remotes.Ranked:FireServer("queue")
		end,
		cancelQueue = function()
			Remotes.Ranked:FireServer("cancel")
		end,
		shop = function()
			openShop()
		end,
		sound = function()
			toggleSound()
		end,
	}
	multiContext = context
	modal = Multiplayer.open(overlays, closeModal, context)
	-- Full-screen view over the scenery: the lobby and mascot step aside until it closes.
	phaseLayer.Visible, mascotLayer.Visible = false, false
end

Shop.build(overlays, function()
	closeModal()
	if roundView then
		roundView.focus()
	end
end, function(hidden: boolean)
	-- The full-screen shop sits over the live scenery, so everything else steps aside.
	phaseLayer.Visible, mascotLayer.Visible, hudLayer.Visible = not hidden, not hidden, not hidden
end)

-- Closes whatever is open the way its own close button would.
local function dismiss()
	if paused then
		resume()
		return
	end
	closeModal()
	if roundView then
		roundView.focus()
	end
end

local function armToggle(key: string, trigger: GuiObject?)
	local shade: GuiObject? = modal or (if Shop.isOpen() then Shop.shade() else nil)
	if not shade or not trigger or not trigger:IsDescendantOf(gui) then
		return
	end
	openKey = key
	local button: TextButton = Ui.make("TextButton", {
		Name = "ToggleCatcher",
		Text = "",
		BackgroundTransparency = 1,
		ZIndex = 1, -- below the modal panel (ZIndex 2)
		Parent = shade,
	})
	local function place()
		local offset = trigger.AbsolutePosition - shade.AbsolutePosition
		button.Position = UDim2.fromOffset(offset.X, offset.Y)
		button.Size = UDim2.fromOffset(
			math.max(trigger.AbsoluteSize.X, Theme.MinTouch),
			math.max(trigger.AbsoluteSize.Y, Theme.MinTouch)
		)
	end
	place()
	local moved = trigger:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	local resized = trigger:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	button.Destroying:Once(function()
		moved:Disconnect()
		resized:Disconnect()
	end)
	button.Activated:Connect(function()
		Sounds.play("click")
		dismiss()
	end)
	catcher = button
end

-- Wraps an opener: pressing its trigger opens it (closing any other modal), pressing again closes it.
local function toggle<A...>(key: string, open: (A...) -> ()): (A...) -> ()
	return function(...: A...)
		if openKey == key then
			dismiss()
			return
		end
		local trigger = Screen.pressed
		open(...)
		armToggle(key, trigger)
	end
end

local changeSetting: (Settings.Key, boolean) -> ()
toggleSound = function()
	changeSetting("sfx", not preferences.sfx)
end

local function openInfo(close: () -> ())
	startOverlay()
	modal = Info.open(overlays, close)
end

local function openSettings(close: () -> ())
	startOverlay()
	modal, refreshSettings = Settings.open(overlays, preferences, changeSetting, close)
end

local home = Home.create(phaseLayer, {
	solo = toggle("solo", beginAscent),
	multiplayer = toggle("multiplayer", openMultiplayer),
	help = toggle("help", function()
		openInfo(closeModal)
	end),
	settings = toggle("settings", function()
		openSettings(closeModal)
	end),
	sound = toggleSound,
	shop = toggle("shop", function()
		openShop()
	end),
	mode = function(mode: string)
		dailySelected = mode == "Daily"
		local nextSelection = table.clone(selection)
		if nextSelection.length == 0 then
			nextSelection.length = 7
		end
		applySelection(nextSelection)
	end,
})
applySelection = function(selected: RunSettings.Settings)
	selection = selected
	home.selection(selection, dailySelected)
end
home.selection(selection)

local ruler = AltitudeBar.create(phaseLayer)
local emoteBar = EmoteBar.create(hudLayer)
local emotesMuted = false
local roomPanel: any = nil
local mascot = Mascot.create(mascotLayer)
-- Clean dark pill shown beneath the mascot during the post-answer ascent showing the submitted answer.
local answerPill = Screen.panel(mascotLayer, {
	Name = "AscentAnswerPill",
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(54, 26),
	BackgroundColor3 = Theme.Slate,
	ZIndex = 4,
}, Theme.PromptEdge)
-- Text is dead-centre at every length; the pill width is measured from the text instead of AutomaticSize.
local answerPillText = Screen.label(answerPill, "", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -16, 1, -6),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	TextTruncate = Enum.TextTruncate.AtEnd,
	TextScaled = false,
	TextSize = 14,
	Font = Theme.BodyBold,
	TextColor3 = Color3.new(1, 1, 1),
	MaxTextSize = 14,
})
local function setAnswerPill(text: string)
	answerPillText.Text = text
	local width = game:GetService("TextService")
		:GetTextSize(text, 14, answerPillText.Font, Vector2.new(1000, 30)).X
	answerPill.Size = UDim2.fromOffset(math.clamp(width + 28, 54, 260), 26)
end
local notice = Screen.panel(overlays, {
	Name = "Notice",
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0),
	ZIndex = 52,
	Size = UDim2.new(1, -36, 0, 38),
}, Theme.GoldEdge)
Ui.make("UISizeConstraint", { MaxSize = Vector2.new(440, 38), Parent = notice })
local noticeText = Screen.label(notice, "", {
	Size = UDim2.new(1, -12, 1, 0),
	Position = UDim2.fromOffset(6, 0),
	MaxTextSize = 16,
	TextColor3 = Theme.Gold,
})
local noticeId = 0

local world = World.create(scene, function(altitude, climb, dt, time, center)
	if not Screen.reduceMotion then
		Preview.update(dt)
	end
	mascot.update(climb, dt, time, center)
	if answerPill.Visible then
		answerPill.Position =
			UDim2.new(0.5, math.round(mascot.offset()), 0, math.round(center + 44 * mascotScale))
	end
	if hud then
		hud.altitude(altitude)
		ruler.update(altitude)
	end
	if roundView then
		roundView.update(center)
	end
	if revealView then
		revealView.update()
	end
	if waitingUpdate then
		waitingUpdate()
	end
end)

local function applyPreferences()
	Sounds.setEnabled(preferences.sfx)
	home.sound(preferences.sfx)
	if hud then
		hud.sound(preferences.sfx)
	end
	if Screen.reduceMotion ~= preferences.reduceMotion then
		Screen.reduceMotion = preferences.reduceMotion
		world.applyMotionPreference()
		ruler.applyMotionPreference()
	end
	if refreshSettings then
		refreshSettings()
	end
end

-- Local changes the saved profile has not confirmed yet; resent until the profile echoes them.
local pendingSettings: { [string]: boolean } = {}
local function sendPendingSettings()
	for key, value in pendingSettings do
		Remotes.Settings:FireServer(key, value)
	end
end

changeSetting = function(key, value)
	preferences[key] = value
	pendingSettings[key] = value
	applyPreferences()
	sendPendingSettings()
	task.delay(2, function()
		if pendingSettings[key] == value then
			sendPendingSettings()
		end
	end)
end

-- Air-rush level per tier: 1 calm breeze .. 4 Sky High torrents, 5 True Noillirk prismatic.
local TIER_LEVEL = { ["True Noillirk"] = 5, ["Sky High"] = 4, ["Jet Stream"] = 3, ["Cloud Nine"] = 2 }
local function setClimb(
	altitude: number,
	count: number,
	popped: boolean,
	lift: number,
	seconds: number?,
	tier: string?,
	delay: number?
)
	targetAltitude, balloons = altitude, count
	local level = if lift > 0 then TIER_LEVEL[tier or ""] or 1 else 0
	world.setAltitude(altitude, seconds, if level > 0 then level else nil, delay)
	if popped then
		world.shake()
	end
	mascot.setCount(count, popped, level)
end

local function updateStats()
	home.update(profile, info)
	Multiplayer.refresh(info)
	if hud then
		hud.stats(score)
		hud.progress(roundNumber, roundTotal, balloons, lastTier, revealedHistory)
	end
end

-- True Noillirk arrival: a brief golden light-burst (never blinding) over the whole screen.
local burst = Screen.frame(overlays, {
	Name = "TrueNoillirkBurst",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BackgroundColor3 = Color3.fromHex("#FFE7A0"),
	Visible = false,
	ZIndex = 40,
})
local function trueNoillirkBurst()
	Sounds.play("sting")
	mascot.crown(true)
	if Screen.reduceMotion then
		return
	end
	world.shimmer()
	burst.Visible = true
	burst.BackgroundTransparency = 0.45
	local tween = game:GetService("TweenService"):Create(
		burst,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	tween.Completed:Once(function()
		burst.Visible = false
	end)
	tween:Play()
end

local function clearPrompt()
	revealToken += 1
	answerPill.Visible = false
	mascot.crown(false)
	if roundView then
		roundView.destroy()
		roundView = nil
	end
	revealView, waitingUpdate = nil, nil
	for _, child in phaseLayer:GetChildren() do
		if child ~= home.root and child ~= ruler.root then
			child:Destroy()
		end
	end
end

local function clearClimb()
	for _, connection in climbConnections do
		connection:Disconnect()
	end
	table.clear(climbConnections)
	if hud then
		hud.root:Destroy()
		hud = nil
	end
	ruler.root.Visible = false
	ruler.players({})
end

local function goHome()
	if leaving then
		return
	end
	leaving = true
	paused = false
	closeModal()
	clearPrompt()
	clearClimb()
	Remotes.Leave:FireServer()
	-- Retry until the server answers with Home, in case a Leave was dropped.
	task.spawn(function()
		while leaving do
			task.wait(2)
			if leaving then
				Remotes.Leave:FireServer()
			end
		end
	end)
end

roomPanel = RoomPanel.create(hudLayer, function()
	goHome()
end, function(muted: boolean)
	emotesMuted = muted
end)

local function openPause()
	if not hud or leaving then
		return
	end
	paused = true
	if roundView then
		roundView.releaseFocus()
	end
	startOverlay()
	modal = Pause.open(
		overlays,
		resume,
		function()
			openInfo(openPause)
		end,
		function()
			openSettings(openPause)
		end,
		goHome,
		if phase == "Round"
				and roundView
				and not roundView.answered()
			then function()
				Remotes.Pass:FireServer(promptId)
				resume()
			end
			else nil,
		if phase == "Round" and promptId ~= ""
			then function()
				Remotes.Report:FireServer(promptId)
				resume()
			end
			else nil
	)
	armToggle("pause", if hud then hud.root:FindFirstChild("Pause") :: GuiObject? else nil)
end

local function startClimb()
	local view = Hud.create(hudLayer, openPause, toggleSound)
	hud = view
	view.sound(preferences.sfx)
	ruler.root.Visible = true
	table.insert(
		climbConnections,
		Remotes.Altitude.OnClientEvent:Connect(function(roomId: number, list: { any })
			if roomId ~= room then
				return
			end
			ruler.players(list)
			roomPanel.set(list)
			for _, entry in list do
				if entry.userId == player.UserId then
					if entry.altitude ~= targetAltitude or entry.balloons ~= balloons then
						setClimb(entry.altitude, entry.balloons, false, 0)
					end
					score = entry.score
					updateStats()
					break
				end
			end
		end)
	)
	table.insert(
		climbConnections,
		Remotes.Bounce.OnClientEvent:Connect(function(id: string, message: string)
			if id == promptId and roundView then
				roundView.bounce(message)
			end
		end)
	)
	table.insert(
		climbConnections,
		Remotes.Hint.OnClientEvent:Connect(function(id: string, answers: { string })
			if id == promptId and roundView then
				if not paused then
					closeModal()
				end
				roundView.hint(answers)
				if not paused then
					roundView.focus()
				end
			end
		end)
	)
end

layout = function()
	local topLeft, bottomRight = GuiService:GetGuiInset()
	local width, height = scene.AbsoluteSize.X, scene.AbsoluteSize.Y
	if width <= 0 or height <= 0 then
		return
	end
	local left, right = math.max(topLeft.X, 12), math.max(bottomRight.X, 12)
	local top, bottom = math.max(topLeft.Y, 60) + 8, math.max(bottomRight.Y, 12) + 4
	local center, scale = height * 0.54, 1
	local bandY = top
	if phase == "Home" then
		center, scale = home.layout(width, height, left, top, right, bottom)
	elseif hud then
		local hudBottom = hud.layout(width, left, top, right)
		bandY = hudBottom + 7
		local stage = bandY + 31
		if roundView then
			center, scale = roundView.layout(width, height, left, bottom, right, stage)
			stageCenter = center
		elseif revealView then
			revealView.layout(width, height, top, bottom)
			-- Hold the prompt's stage line so the world stays still while the mascot glides to center.
			center = stageCenter or height * 0.42
		end
		local rulerBottom = height - bottom - (if roundView then 100 else 0)
		ruler.layout(width, right, stage, rulerBottom - stage)
	end
	mascotScale = scale
	mascot.layout(scale)
	-- Left resting perch (~14%) while the prompt card is open; center stage for the ascent and reveal.
	-- Beat 1 glides to center in CenterGlideSeconds; NEXT glides back to the perch a touch slower.
	mascot.perch(
		if roundView then math.max(width * 0.14, left + 64 * scale) - width / 2 else 0,
		if roundView then 0.4 else Config.CenterGlideSeconds
	)
	local barTop = top + (if hud then 150 else 110)
	emoteBar.layout(width, height, bottom)
	if roomPanel then
		local panelW = math.min(250, math.max(180, width * 0.28))
		local panelX = math.max(left, width - right - 102 - panelW)
		roomPanel.layout(panelX, barTop, panelW, height - barTop - bottom - 86)
	end
	world.layout(center, height, bandY, hud ~= nil)
	notice.Position = UDim2.new(0.5, 0, 0, if hud then bandY + 29 else top + 50)
end

local function show(nextPhase: string, payload: { [string]: any })
	if nextPhase == "HomeInfo" then
		info = payload
		updateStats()
		return
	end
	if nextPhase == "Locked" then
		if not leaving and payload.room == room and payload.promptId == promptId and roundView then
			roundView.lock(payload.text)
		end
		return
	end

	local climbing = nextPhase == "Round" or nextPhase == "Reveal"
	if leaving then
		if nextPhase ~= "Home" then
			return
		end
		leaving = false
	end
	local newRoom = payload.room or 0
	if payload.code then
		lastCode = payload.code
	end
	local sameClimb = hud ~= nil and newRoom == room and climbing
	if not (paused and sameClimb) then
		paused = false
		closeModal()
	end
	clearPrompt()
	if not sameClimb then
		clearClimb()
	end

	phase, room, promptId = nextPhase, newRoom, payload.promptId or ""
	-- Emotes belong to multiplayer rooms only, never the lobby or a solo climb.
	emoteBar.root.Visible = climbing and payload.kind == "Party"
	roomPanel.root.Visible = emoteBar.root.Visible
	home.root.Visible = phase == "Home"
	if phase == "Home" then
		info, score = payload, 0
		setClimb(0, 3, false, 0)
		if pendingRankedTab then
			pendingRankedTab = false
			task.defer(openMultiplayer, "ranked")
		end
	elseif phase == "Gather" or phase == "Queued" then
		score = 0
		setClimb(0, 3, false, 0)
		waitingUpdate = Waiting.create(phaseLayer, phase, payload, goHome)
	elseif climbing then
		if not hud then
			startClimb()
		end
		score, roundNumber, roundTotal = payload.score, payload.round, payload.total
		tierHistory = payload.tierHistory or {}
		local ascentDuration = 0
		if phase == "Reveal" and (payload.lift or 0) > 0 and not Screen.reduceMotion then
			ascentDuration = payload.ascentSeconds or World.climbDuration(payload.lift or 0)
		end
		if phase == "Round" or ascentDuration > 0 then
			-- Keep the active prompt square unfilled/white during Round and Ascent until climb finishes.
			revealedHistory = {}
			for i = 1, math.max(0, roundNumber - 1) do
				if tierHistory[i] then
					revealedHistory[i] = tierHistory[i]
				end
			end
			lastTier = payload.lastTier
		else
			revealedHistory = tierHistory
			lastTier = payload.lastTier or payload.tier
		end
		-- Two beats: the mascot glides to center first, then the world scrolls beneath it.
		local glide = if ascentDuration > 0 then Config.CenterGlideSeconds else 0
		setClimb(
			payload.altitude,
			payload.balloons,
			payload.popped == true,
			payload.lift or 0,
			ascentDuration,
			payload.tier,
			glide
		)
		if phase == "Round" then
			local view = Round.create(
				phaseLayer,
				payload,
				toggle("boosts", function()
					openShop("Boosts")
				end),
				function()
					return not paused and not leaving and not Shop.isOpen()
				end
			)
			roundView = view
			view.theme(profile.equippedTheme or "Parchment")
		else
			local view = Reveal.create(phaseLayer, payload, ascentDuration > 0)
			revealView = view
			if ascentDuration > 0 then
				local pillLabel = payload.guess or payload.canonical or ""
				if pillLabel ~= "" then
					setAnswerPill(pillLabel)
					answerPill.Visible = true
				end
				local token = revealToken
				task.delay(glide + ascentDuration, function()
					if revealToken ~= token or phase ~= "Reveal" then
						return
					end
					answerPill.Visible = false
					revealedHistory = tierHistory
					lastTier = payload.lastTier or payload.tier
					if hud then
						hud.progress(roundNumber, roundTotal, balloons, lastTier, revealedHistory)
					end
					if payload.tier == "True Noillirk" then
						trueNoillirkBurst()
					end
					view.reveal()
				end)
			elseif payload.tier == "True Noillirk" then
				trueNoillirkBurst()
			end
		end
	elseif phase == "Results" then
		local rematch = payload.settings :: RunSettings.Settings
		Results.create(
			phaseLayer,
			payload,
			goHome,
			if payload.daily
				then nil
				elseif payload.ranked then function()
					-- Ranked "again" re-queues and shows the RANKED tab with the live search.
					pendingRankedTab = true
					Remotes.Ranked:FireServer("queue")
					goHome()
				end
				else function()
					join(payload.kind, rematch)
				end
		)
	end
	updateStats()
	layout()
end

observe(UserInputService.InputBegan:Connect(function(input: InputObject)
	if
		(input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB)
		and (modal or Shop.isOpen())
	then
		dismiss()
	end
end))
observe(scene:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
observe(GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout))
observe(Remotes.State.OnClientEvent:Connect(show))
observe(Remotes.Profile.OnClientEvent:Connect(function(value: { [string]: any })
	profile = value
	local saved = value.settings
	if saved then
		preferences.sfx = saved.sfx ~= false
		preferences.reduceMotion = saved.reduceMotion == true
		preferences.tradeRequests = saved.tradeRequests == true
		for key, pendingValue in pendingSettings do
			if (saved :: any)[key] == pendingValue then
				pendingSettings[key] = nil
			else
				(preferences :: any)[key] = pendingValue
			end
		end
		applyPreferences()
		sendPendingSettings()
	end
	Shop.refresh(profile)
	if refreshInventory then
		refreshInventory(profile)
	end
	mascot.colors(profile.equippedSkin or "Sunrise", profile.equippedMascot or "Capybara")
	emoteBar.mascot(profile.equippedMascot or "Capybara")
	emoteBar.set(profile.emoteBar)
	if roundView then
		roundView.theme(profile.equippedTheme or "Parchment")
	end
	if multiContext then
		multiContext.profile = profile
		Multiplayer.ranked()
	end
	-- Last month's ranked rewards: shown once, until the server hears the acknowledgement.
	local claim = value.seasonClaim
	if claim and claimShown ~= claim.season then
		claimShown = claim.season
		local shade: Frame
		shade = RankedUi.claim(overlays, claim, function()
			shade:Destroy()
			Remotes.Ranked:FireServer("ack")
		end)
	end
	updateStats()
end))
observe(Remotes.Ranked.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "queue" then
		rankedQueue = data
		if multiContext then
			multiContext.queue = data
			Multiplayer.ranked()
		end
	end
end))
observe(Remotes.Emote.OnClientEvent:Connect(function(userId: number, id: string)
	if userId == player.UserId then
		mascot.emote(id)
	elseif roomPanel and not emotesMuted then
		roomPanel.emote(userId, id)
	end
end))
observe(Remotes.Notice.OnClientEvent:Connect(function(message: string)
	noticeId += 1
	local id = noticeId
	noticeText.Text = message
	notice.Visible = true
	task.delay(3.5, function()
		if notice.Parent and noticeId == id then
			notice.Visible = false
		end
	end)
end))
gui.Destroying:Once(function()
	for _, connection in connections do
		connection:Disconnect()
	end
	clearClimb()
	world.destroy()
end)

applyPreferences()
show("Home", info)
Remotes.Sync:FireServer()
