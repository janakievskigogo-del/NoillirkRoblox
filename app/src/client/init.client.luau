--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RunSettings = require(Shared.RunSettings)
local Theme = require(Shared.Theme)
local AltitudeBar = require(script.AltitudeBar)
local Preview = require(script.Preview)
local Mascot = require(script.Mascot)
local Screen = require(script.Screen)
local Shop = require(script.Shop)
local Home = require(script.Screens.Home)
local Hud = require(script.Screens.Hud)
local Info = require(script.Screens.Info)
local Inventory = require(script.Screens.Inventory)
local Setup = require(script.Screens.Setup)
local Waiting = require(script.Screens.Waiting)
local Round = require(script.Screens.Round)
local Reveal = require(script.Screens.Reveal)
local Results = require(script.Screens.Results)
local World = require(script.World)
local Ui = require(script.Ui)

local gui = Ui.make("ScreenGui", {
	Name = "NoillirkGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
}) :: ScreenGui
local scene = Screen.frame(gui, { Name = "Scene", Size = UDim2.fromScale(1, 1) })
local mascotLayer = Screen.frame(gui, { Name = "MascotLayer", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
local hudLayer = Screen.frame(gui, { Name = "Controls", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
local phaseLayer = Screen.frame(gui, { Name = "CurrentScreen", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
local overlays = Screen.frame(gui, { Name = "Overlays", Size = UDim2.fromScale(1, 1), ZIndex = 5 })

local settings = RunSettings.defaults()
local profile: { [string]: any } = {}
local info: { [string]: any } = { online = 0, standings = {} }
local phase = "Home"
local room = 0
local promptId = ""
local score, targetAltitude, balloons = 0, 0, 3
local isRound = false
local resultSettings: RunSettings.Settings = RunSettings.defaults()
local modal: Frame? = nil
local confirmingExit = false
local modalProfile: (({ [string]: any }) -> ())? = nil
local roundView: typeof(Round.create(phaseLayer, {}, function() end, function()
	return true
end))? = nil
local revealView: typeof(Reveal.create(phaseLayer, {}))? = nil
local resultsView: typeof(Results.create(phaseLayer, {}, {} :: any))? = nil
local waitingUpdate: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}

local function observe(connection: RBXScriptConnection)
	table.insert(connections, connection)
end

local function goHome()
	Remotes.Leave:FireServer()
end

local function closeModal()
	if modal then
		modal:Destroy()
		modal = nil
	end
	confirmingExit = false
	modalProfile = nil
	Shop.close()
end

local function confirmExit()
	if not isRound or confirmingExit then
		return
	end
	if roundView then
		roundView.releaseFocus()
	end
	closeModal()
	confirmingExit = true
	local shade, body = Screen.modal(overlays, "Leave this run?", closeModal, Vector2.new(400, 198))
	modal = shade
	Screen.label(body, "You'll end your run and return to Home.", {
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 1, -52),
		TextWrapped = true,
		MaxTextSize = 16,
	})
	local row = Screen.row(body, 44)
	row.Position = UDim2.new(0, 0, 1, -44)
	local stay = Screen.button(row, "Stay", closeModal)
	local leave = Screen.button(row, "Leave run", function()
		closeModal()
		goHome()
	end)
	Screen.accent(leave, Theme.Gold)
	Screen.columns(row, { stay, leave })
end

local function join(kind: string, selected: RunSettings.Settings)
	Remotes.Join:FireServer(kind, selected)
end

local function openSetup(unlimited: boolean, initial: RunSettings.Settings?)
	closeModal()
	local prepared = table.clone(initial or settings)
	if unlimited then
		prepared.format, prepared.length = "Unlimited", 0
	end
	modal = Setup.open(overlays, prepared, closeModal, function(selection)
		settings.scoring, settings.topic = selection.scoring, selection.topic
		closeModal()
		join("Solo", selection)
	end)
end

local function shop(tab: string?)
	closeModal()
	Shop.open(tab, if phase == "Round" then { roomId = room, promptId = promptId } else nil)
end

Shop.build(overlays)

local home = Home.create(phaseLayer, settings, {
	party = function()
		join("Party", settings)
	end,
	solo = openSetup,
	info = function(title)
		closeModal()
		modal = Info.open(overlays, title, info, closeModal)
	end,
	shop = shop,
	cosmetics = function()
		closeModal()
		modal, modalProfile = Inventory.open(overlays, profile, closeModal)
	end,
})
local hud = Hud.create(hudLayer, confirmExit, function()
	if phase == "Round" or phase == "Reveal" then
		Remotes.Report:FireServer(promptId)
	end
end)
local ruler = AltitudeBar.create(hudLayer)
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

local world = World.create(scene, function(altitude, climb, dt, time, center)
	Preview.update(dt)
	mascot.update(climb, dt, time, center)
	if isRound then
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

local function layout()
	local topLeft, bottomRight = GuiService:GetGuiInset()
	local width, height = scene.AbsoluteSize.X, scene.AbsoluteSize.Y
	if width <= 0 or height <= 0 then
		return
	end
	local narrow = width < 640
	local safeY = math.max(topLeft.Y, 60) + 8
	local bandY = safeY + (if narrow then 129 else 54)
	local center = if phase == "Home"
		then math.min(height * 0.45, height - 137)
		elseif isRound then math.max(safeY + 146, height * 0.65)
		else height * 0.49
	center = math.clamp(center, math.min(height * 0.43, 215), math.max(0, height - 38))
	local right = math.max(10, bottomRight.X)
	local scale = 1
	if roundView then
		center, scale = roundView.layout(width, height, safeY, bottomRight.Y, right, bandY + 29)
	end
	mascot.layout(scale)
	home.layout(width, height, safeY, center)
	local toolbarBottom = hud.layout(width, topLeft.X, safeY, right)
	local rulerTop = math.max(bandY + 29, toolbarBottom + 7)
	local rulerBottom = height - math.max(14, bottomRight.Y + 10) - (if phase == "Round" then 120 else 0)
	ruler.layout(width, right, rulerTop, rulerBottom - rulerTop)
	world.layout(center, height, bandY, isRound)
	notice.Position =
		UDim2.new(0.5, 0, 0, if isRound then safeY + (if narrow then 167 else 87) else safeY + 125)
	if revealView then
		revealView.layout(width, height, safeY, bottomRight.Y)
	end
	if resultsView then
		resultsView.layout(width)
	end
end

local function updateStats()
	home.update(profile, info)
	hud.stats(score, profile.bestAltitude or 0)
	if resultsView then
		resultsView.update(profile)
	end
end

local function setClimb(altitude: number, count: number, popped: boolean, lift: number)
	targetAltitude, balloons = altitude, count
	world.setAltitude(altitude)
	if popped then
		world.shake()
	end
	mascot.setCount(count, popped, lift)
end

local function teardown()
	roundView, revealView, resultsView, waitingUpdate = nil, nil, nil, nil
	for _, child in phaseLayer:GetChildren() do
		if child ~= home.root then
			child:Destroy()
		end
	end
end

local function show(nextPhase: string, payload: { [string]: any })
	if nextPhase == "HomeInfo" then
		info = payload
		updateStats()
		return
	elseif nextPhase == "Locked" then
		if payload.room == room and payload.promptId == promptId and roundView then
			roundView.lock(payload.text)
		end
		return
	end

	local newRoom = payload.room or 0
	local nextIsRound = nextPhase == "Round" or nextPhase == "Reveal"
	local sameGather = nextPhase == "Gather" and phase == "Gather" and newRoom == room
	local keepExit = confirmingExit and nextIsRound and isRound and newRoom == room
	if not sameGather and not keepExit then
		closeModal()
	end
	hud.hideTooltip()
	teardown()
	if newRoom ~= room or not nextIsRound then
		ruler.players({})
	end
	phase, room, promptId = nextPhase, newRoom, payload.promptId or ""
	isRound = nextIsRound
	home.root.Visible = phase == "Home"
	ruler.root.Visible, hud.root.Visible = isRound, isRound

	if phase == "Home" then
		info = payload
		score = 0
		setClimb(0, 3, false, 0)
	elseif phase == "Gather" or phase == "Queued" then
		score = 0
		setClimb(0, 3, false, 0)
		waitingUpdate = Waiting.create(phaseLayer, phase, payload, goHome)
	elseif phase == "Round" then
		score = payload.score
		setClimb(payload.altitude, payload.balloons, false, 0)
		hud.progress(payload.round, payload.total)
		local view = Round.create(phaseLayer, payload, function()
			shop("Boosts")
		end, function()
			return not confirmingExit
		end)
		roundView = view
		view.theme(profile.equippedTheme or "Parchment")
	elseif phase == "Reveal" then
		score = payload.score
		setClimb(payload.altitude, payload.balloons, payload.popped == true, payload.lift)
		hud.progress(payload.round, payload.total)
		revealView = Reveal.create(phaseLayer, payload)
	elseif phase == "Results" then
		resultSettings = payload.settings
		resultsView = Results.create(phaseLayer, payload, {
			home = goHome,
			again = function()
				join(payload.kind, resultSettings)
			end,
			party = function()
				join("Party", settings)
			end,
			topic = function()
				openSetup(false, resultSettings)
			end,
		})
	end
	updateStats()
	layout()
end

observe(scene:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
observe(GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout))
observe(Remotes.State.OnClientEvent:Connect(show))
observe(Remotes.Altitude.OnClientEvent:Connect(function(roomId: number, list: { any })
	if roomId ~= room or not isRound then
		return
	end
	ruler.players(list)
	for _, entry in list do
		if entry.userId == Players.LocalPlayer.UserId then
			if entry.altitude ~= targetAltitude or entry.balloons ~= balloons then
				setClimb(entry.altitude, entry.balloons, false, 0)
			end
			score = entry.score
			hud.stats(score, profile.bestAltitude or 0)
			break
		end
	end
end))
observe(Remotes.Hint.OnClientEvent:Connect(function(id: string, answers: { string })
	local view = roundView
	if id == promptId and view then
		closeModal()
		view.hint(answers)
	end
end))
observe(Remotes.Profile.OnClientEvent:Connect(function(value: { [string]: any })
	profile = value
	Shop.refresh(profile)
	if modalProfile then
		modalProfile(profile)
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
	ruler.destroy()
	world.destroy()
end)

show("Home", info)
Remotes.Sync:FireServer()
