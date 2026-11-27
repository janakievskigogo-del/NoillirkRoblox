--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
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
local Inventory = require(script.Screens.Inventory)
local Pause = require(script.Screens.Pause)
local Reveal = require(script.Screens.Reveal)
local Results = require(script.Screens.Results)
local Round = require(script.Screens.Round)
local Settings = require(script.Screens.Settings)
local Setup = require(script.Screens.Setup)
local Waiting = require(script.Screens.Waiting)
local World = require(script.World)
local Ui = require(script.Ui)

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
local modal: Frame? = nil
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

local function closeModal()
	if modal then
		modal:Destroy()
		modal = nil
	end
	refreshInventory, refreshSettings = nil, nil
	Shop.close()
	phaseLayer.Interactable, hudLayer.Interactable = true, true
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
		selection = selected
		closeModal()
		join("Solo", selected)
	end)
end

local function openShop(tab: string?)
	startOverlay()
	if roundView then
		roundView.releaseFocus()
	end
	Shop.open(tab, if phase == "Round" then { roomId = room, promptId = promptId } else nil)
end

local function openCosmetics()
	startOverlay()
	modal, refreshInventory = Inventory.open(overlays, profile, closeModal)
end

local upcoming: { [string]: { title: string, detail: string } } = {
	Limited = { title = "GLITCH DROP", detail = "Look for limited-edition skins in the Glitch Drop." },
	Trade = { title = "TRADE", detail = "Swap skins with other climbers." },
	Leaderboard = { title = "LEADERBOARD", detail = "See how your best altitude ranks among other climbers." },
	Ranked = { title = "RANKED 1V1", detail = "Challenge another climber in a ranked head-to-head match." },
	CreateParty = {
		title = "CREATE PARTY",
		detail = "Set up a private climb and invite friends with a party code.",
	},
	JoinParty = { title = "JOIN PARTY", detail = "Enter a friend’s party code to climb together." },
	Code = { title = "CODE", detail = "Redeem Noillirk codes for in-game rewards." },
}

local function openUpcoming(key: string)
	startOverlay()
	local entry = upcoming[key]
	local shade, body = Screen.modal(overlays, entry.title, closeModal, Vector2.new(420, 208))
	modal = shade
	local scroll = Screen.scroll(body, UDim2.fromScale(1, 1))
	Screen.stack(scroll, 4, 6)
	Screen.label(scroll, "Coming in the next update", { Font = Theme.Title, TextColor3 = Theme.Gold })
	Screen.label(
		scroll,
		entry.detail,
		{ TextWrapped = true, Size = UDim2.new(1, 0, 0, 53), MaxTextSize = 16 }
	)
end

Shop.build(overlays, function()
	closeModal()
	if roundView then
		roundView.focus()
	end
end)

local changeSetting: (Settings.Key, boolean) -> ()
local function toggleSound()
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
	party = function()
		join(
			"Party",
			{ scoring = selection.scoring, topic = selection.topic, length = Config.SkyClimbRounds }
		)
	end,
	solo = openSetup,
	help = function()
		openInfo(closeModal)
	end,
	settings = function()
		openSettings(closeModal)
	end,
	sound = toggleSound,
	shop = openShop,
	cosmetics = openCosmetics,
	upcoming = openUpcoming,
})

local ruler = AltitudeBar.create(phaseLayer)
local mascot = Mascot.create(mascotLayer)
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
local nextClockUpdate = 0

local world = World.create(scene, function(altitude, climb, dt, time, center)
	if not Screen.reduceMotion then
		Preview.update(dt)
	end
	mascot.update(climb, dt, time, center)
	if hud then
		hud.altitude(altitude)
		ruler.update(altitude)
	elseif phase == "Home" and time >= nextClockUpdate then
		nextClockUpdate = time + 1
		home.updateTime()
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

local function setClimb(altitude: number, count: number, popped: boolean, lift: number)
	targetAltitude, balloons = altitude, count
	world.setAltitude(altitude)
	if popped then
		world.shake()
	end
	mascot.setCount(count, popped, lift)
end

local function updateStats()
	home.update(profile, info)
	if hud then
		hud.stats(score)
		hud.progress(roundNumber, roundTotal, balloons, lastTier)
	end
end

local function clearPrompt()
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
		elseif revealView then
			revealView.layout(width, height, top, bottom)
		end
		local rulerBottom = height - bottom - (if roundView then 100 else 0)
		ruler.layout(width, right, stage, rulerBottom - stage)
	end
	mascot.layout(scale)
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
	home.root.Visible = phase == "Home"
	if phase == "Home" then
		info, score = payload, 0
		setClimb(0, 3, false, 0)
		home.updateTime()
	elseif phase == "Gather" or phase == "Queued" then
		score = 0
		setClimb(0, 3, false, 0)
		waitingUpdate = Waiting.create(phaseLayer, phase, payload, goHome)
	elseif climbing then
		if not hud then
			startClimb()
		end
		score, roundNumber, roundTotal = payload.score, payload.round, payload.total
		lastTier = payload.lastTier or payload.tier
		setClimb(payload.altitude, payload.balloons, payload.popped == true, payload.lift or 0)
		if phase == "Round" then
			local view = Round.create(phaseLayer, payload, function()
				openShop("Boosts")
			end, function()
				return not paused and not leaving and not Shop.isOpen()
			end)
			roundView = view
			view.theme(profile.equippedTheme or "Parchment")
		else
			revealView = Reveal.create(phaseLayer, payload)
		end
	elseif phase == "Results" then
		local rematch = payload.settings :: RunSettings.Settings
		Results.create(phaseLayer, payload, goHome, function()
			join(payload.kind, rematch)
		end)
	end
	updateStats()
	layout()
end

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
	if roundView then
		roundView.theme(profile.equippedTheme or "Parchment")
	end
	updateStats()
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
