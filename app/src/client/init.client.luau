--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local RunSettings = require(Shared.RunSettings)
local Scoring = require(Shared.Scoring)
local SkyTakeoverOwner = require(Shared.SkyTakeoverOwner)
local Theme = require(Shared.Theme)
local AltitudeBar = require(script.AltitudeBar)
local Mascot = require(script.Mascot)
local MascotSpectacle = require(script.MascotSpectacle)
local Preview = require(script.Preview)
local Screen = require(script.Screen)
local Shop = require(script.Shop)
local SkyTakeover = require(script.SkyTakeover)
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
local Toolbar = require(script.Screens.Toolbar)
local Waiting = require(script.Screens.Waiting)
local RankedUi = require(script.Screens.RankedUi)
local World = require(script.World)
local Ui = require(script.Ui)
local EmoteBar = require(script.EmoteBar)
local RoomPanel = require(script.RoomPanel)
local Kit = require(script.Spectacles.Kit)

local player = Players.LocalPlayer
local starterGui = game:GetService("StarterGui")
task.spawn(function()
	for _ = 1, 8 do
		local ok = pcall(function()
			starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end)
		if ok then
			return
		end
		task.wait(0.25)
	end
end)

-- Order 0 paints through cutouts. The UI uses device coordinates, with the
-- interactive content below the live core bar and only its free region reused.
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
pcall(function()
	starterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)
pcall(function()
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)
local art = Ui.make("ScreenGui", {
	Name = "NoillirkWorld",
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
	ClipToDeviceSafeArea = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui
local function safeGui(name: string, order: number): ScreenGui
	return Ui.make("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
end
local gui = safeGui("NoillirkGui", 2)
local overlayGui = safeGui("NoillirkMenus", 4)
local settingsGui = safeGui("NoillirkSettings", 6)
local scene = Screen.frame(art, { Name = "Scene", Size = UDim2.fromScale(1, 1) })
local mascotLayer = Screen.frame(art, { Name = "MascotLayer", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
local safe = Screen.frame(gui, { Name = "SafeContent", Size = UDim2.fromScale(1, 1) })
local phaseLayer = Screen.frame(safe, { Name = "CurrentScreen", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
local hudLayer = Screen.frame(safe, { Name = "Controls", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
local overlays = Screen.frame(overlayGui, { Name = "Overlays", Size = UDim2.fromScale(1, 1), ZIndex = 5 })
local settingsLayer =
	Screen.frame(settingsGui, { Name = "SettingsLayer", Size = UDim2.fromScale(1, 1), ZIndex = 6 })
local topbar = Screen.frame(settingsGui, { Name = "Topbar", Size = UDim2.fromScale(1, 1), ZIndex = 7 })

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
local perchClearance = 0
local typingPerch: Vector2? = nil
local modal: Frame? = nil
local settingsModal: Frame? = nil
local lastCode: string? = nil
local applySelection: (RunSettings.Settings) -> ()
local dailySelected = false
local toggleSound: () -> ()
local paused = false
local refreshInventory: (({ [string]: any }) -> ())? = nil
local refreshSettings: (() -> ())? = nil
type RoundView = typeof(Round.create(phaseLayer, {}, function() end, function()
	return true
end))
local roundView: RoundView? = nil
local closingRound: RoundView? = nil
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
	refreshInventory = nil
	Shop.close()
	phaseLayer.Interactable, hudLayer.Interactable = settingsModal == nil, settingsModal == nil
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

-- BEGIN ASCENT: Daily starts (or resumes) today's run directly; Classic opens the solo setup.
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

local function openMultiplayer()
	startOverlay()
	local context: Multiplayer.Context = {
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
		shop = function()
			openShop()
		end,
		sound = function()
			toggleSound()
		end,
	}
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

local function closeSettings()
	if settingsModal then
		settingsModal:Destroy()
		settingsModal, refreshSettings = nil, nil
	end
	overlays.Interactable = true
	local unobstructed = not modal and not Shop.isOpen()
	phaseLayer.Interactable, hudLayer.Interactable = unobstructed, unobstructed
	if unobstructed and roundView then
		roundView.focus()
	end
end

-- Closes whatever is open the way its own close button would.
local function dismiss()
	if settingsModal then
		closeSettings()
		return
	end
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
	if not shade or not trigger or not trigger:IsDescendantOf(playerGui) then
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

local function openSettings()
	if settingsModal then
		closeSettings()
		return
	end
	settingsModal, refreshSettings = Settings.open(settingsLayer, preferences, changeSetting, closeSettings)
	overlays.Interactable, phaseLayer.Interactable, hudLayer.Interactable = false, false, false
	if roundView then
		roundView.releaseFocus()
	end
end

local settingsGear = Toolbar.control(topbar, "Settings", openSettings)
local home = Home.create(phaseLayer, {
	solo = toggle("solo", beginAscent),
	multiplayer = toggle("multiplayer", openMultiplayer),
	help = toggle("help", function()
		openInfo(closeModal)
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
}, settingsLayer)
applySelection = function(selected: RunSettings.Settings)
	selection = selected
	home.selection(selection, dailySelected)
end
home.selection(selection)

local ruler = AltitudeBar.create(phaseLayer, function()
	layout()
end)
local emoteBar = EmoteBar.create(hudLayer)
local emotesMuted = false
local roomPanel: any = nil
local playersOpen = false
local inParty = false
local localStage = Screen.frame(mascotLayer, { Name = "LocalStage", Size = UDim2.fromScale(1, 1) })
local mascot = Mascot.create(localStage)

local REVEAL_ROW = 31
local takeoverPill = Screen.panel(hudLayer, {
	Name = "TakeoverOwner",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.new(1, -32, 0, 25),
	BackgroundColor3 = Theme.Slate,
	Interactable = false,
	Visible = false,
}, Theme.GoldEdge)
local takeoverCorner = takeoverPill:FindFirstChildOfClass("UICorner")
if takeoverCorner then
	takeoverCorner.CornerRadius = UDim.new(0.5, 0)
end
local takeoverEdge = takeoverPill:FindFirstChildOfClass("UIStroke")
Ui.make("UISizeConstraint", { MaxSize = Vector2.new(415, 25), Parent = takeoverPill })
local takeoverLabel = Screen.label(takeoverPill, "", {
	Position = UDim2.fromOffset(8, 0),
	Size = UDim2.new(1, -16, 1, 0),
	TextColor3 = Theme.Gold,
	MaxTextSize = 14,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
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
local renderTakeover: (number, number, number?, number) -> () = function() end
local ascentAt: number? = nil
local driftStart: number? = nil
local localAscentSeconds = 0
local primeAscentSeconds: number? = nil
local STILL_SECONDS = 1.5
local driftLevel = 0
-- Fraction of the screen width the mascot sweeps either side of center, per air-rush tier (Grounded..True Noillirk).
local DRIFT_SWEEP = { 0.03, 0.07, 0.12, 0.17, 0.22 }

-- Fluid S-curve across the ascent: eases out of center, swings left then right, and settles back on X = 0.
local function driftOffset(age: number?, duration: number): number
	if not age or driftLevel <= 0 or duration <= 0 or Screen.reduceMotion then
		return 0
	end
	local u = age / duration
	if u <= 0 or u >= 1 then
		return 0
	end
	local width = art.AbsoluteSize.X
	-- Stay clear of the altitude ruler on the right and the HUD on the left.
	local limit = math.max(0, width * 0.5 - 170)
	local amplitude = math.min(width * DRIFT_SWEEP[math.clamp(driftLevel, 1, 5)], limit)
	local envelope = math.sin(math.pi * u) ^ 0.8
	return -math.sin(u * math.pi * 2.5) * amplitude * envelope
end

local function flightAlpha(age: number, duration: number): number
	return math.clamp(math.min(age / 0.18, (duration - age) / 0.38), 0, 1)
end

local world = World.create(scene, function(altitude, climb, dt, time, center)
	if not Screen.reduceMotion then
		Preview.update(dt)
	end
	local startsAt = ascentAt
	local age = if startsAt
		then workspace:GetServerTimeNow() - startsAt + (if Screen.reduceMotion
			then Config.CenterGlideSeconds
			else 0)
		else nil
	local alpha: number? = nil
	local drift = 0
	if age then
		local start = driftStart or time
		driftStart = start
		local u = math.clamp((time - start) / Config.CenterGlideSeconds, 0, 1)
		drift = driftOffset(age, localAscentSeconds) * u * u * (3 - 2 * u)
		local duration = if Screen.reduceMotion and localAscentSeconds > 0
			then STILL_SECONDS
			else localAscentSeconds
		alpha = flightAlpha(age, duration)
	end
	if roundView then
		local cardLeft, cardWidth, cardTop = roundView.cardBounds()
		local origin = safe.AbsolutePosition - art.AbsolutePosition
		mascot.perch(
			if typingPerch
				then typingPerch.X
				else origin.X + cardLeft + cardWidth * 0.08 - art.AbsoluteSize.X / 2,
			if typingPerch then 0 else 0.4,
			if typingPerch then typingPerch.Y else origin.Y + cardTop - perchClearance
		)
	end
	mascot.drift(drift)
	mascot.update(
		climb,
		dt,
		time,
		center,
		nil,
		age,
		alpha,
		if profile.equippedMascot == "NoillirkPrime" then primeAscentSeconds else nil
	)
	renderTakeover(dt, time, age, center)
	if hud then
		hud.altitude(altitude)
		ruler.update(altitude)
	end
	if roundView then
		roundView.update()
	end
	if closingRound and not closingRound.updateFade() then
		closingRound.destroy()
		closingRound = nil
	end
	if revealView then
		revealView.update()
	end
	if waitingUpdate then
		waitingUpdate()
	end
end)

type RoundFlight = { userId: number, ascentSeconds: number }
type SceneFlight = RoundFlight & { mascot: string }
local sky = SkyTakeover.create(world.layer, 2)
local frameBudget =
	Kit.frameBudget(SkyTakeover.maxLimit() + Kit.mascotLimit + Kit.launchLimit + Config.PartyCapacity - 1)
local owner: SceneFlight? = nil
local roomFlights: { RoundFlight } = {}
local auraAlphas: { [number]: number } = {}

local function roomFlightAlpha(flight: RoundFlight, age: number): number
	return flightAlpha(age, if Screen.reduceMotion then STILL_SECONDS else flight.ascentSeconds)
end

local function startTakeover(payload: { [string]: any }, ascentDuration: number)
	local candidates: { SkyTakeoverOwner.Climber } = {}
	if payload.kind ~= "Party" then
		local id = Catalog.mascot(profile.equippedMascot).id
		if ascentDuration > 0 and SkyTakeover.supports(id) then
			owner = { userId = player.UserId, mascot = id, ascentSeconds = ascentDuration }
			sky.prepare(id)
		end
		return
	end

	local entries: { [number]: any } = {}
	for _, entry in payload.players or {} do
		local def = Catalog.mascot(entry.mascot)
		entries[entry.userId] = entry
		table.insert(candidates, {
			userId = entry.userId,
			rarity = def.rarity,
			points = entry.points,
			submittedAt = entry.submittedAt,
		})
		if entry.lift > 0 and entry.userId ~= player.UserId then
			table.insert(roomFlights, {
				userId = entry.userId,
				ascentSeconds = if entry.ascentSeconds > 0
					then entry.ascentSeconds
					else World.climbDuration(entry.lift),
			})
		end
	end
	local userId = SkyTakeoverOwner.select(candidates)
	local winner = userId and entries[userId]
	if not winner then
		return
	end
	local def = Catalog.mascot(winner.mascot)
	local tint = Catalog.color(def.rarity)
	takeoverLabel.Text = `★ BEST ANSWER: {winner.name} • {def.name}`
	takeoverLabel.TextColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.22)
	takeoverPill.BackgroundColor3 = Theme.Slate:Lerp(tint, 0.16)
	if takeoverEdge then
		takeoverEdge.Color = tint
	end
	takeoverPill.Visible = true
	if SkyTakeover.supports(def.id) then
		owner = {
			userId = winner.userId,
			mascot = def.id,
			ascentSeconds = if winner.ascentSeconds > 0
				then winner.ascentSeconds
				elseif winner.lift > 0 then World.climbDuration(winner.lift)
				else STILL_SECONDS,
		}
		sky.prepare(def.id)
	end
end

renderTakeover = function(dt, time, elapsed, center)
	local age = elapsed or 0
	local selected = owner
	local alpha = if selected then roomFlightAlpha(selected, age) else 0
	if selected and alpha > 0 then
		local frequency = if selected.mascot == "AstralSovereign"
			then Kit.astralFrequency
			elseif selected.mascot == "TungTungSahur" then Kit.tungFrequency
			else Kit.drumFrequency
		local localAnchor = if selected.userId == player.UserId
			then MascotSpectacle.anchor(localStage, selected.mascot)
			else nil
		local stageAnchor = mascotLayer.AbsolutePosition + Vector2.new(mascotLayer.AbsoluteSize.X / 2, center)
		local cycles = MascotSpectacle.timedCycles(age, frequency)
		local impact: Vector2? = nil
		if localAnchor then
			cycles = MascotSpectacle.cycles(localStage, selected.mascot) or cycles
			impact = MascotSpectacle.impactAnchor(localStage, selected.mascot)
		elseif selected.mascot == "TungTungSahur" then
			-- Spectators keep their own mascot; the props are smacked in the sky above it instead.
			stageAnchor -= Vector2.new(0, mascotLayer.AbsoluteSize.Y * 0.3)
			impact = stageAnchor
		end
		sky.play(selected.mascot, alpha, localAnchor or stageAnchor, cycles, age, impact)
	else
		sky.stop()
	end
	sky.update(dt)
	local active = sky.activeCount()
	world.takeover(active > 1)

	frameBudget.reset()
	frameBudget.claim(mascot.activeEffects())
	frameBudget.claim(active)
	table.clear(auraAlphas)
	for _, flight in roomFlights do
		auraAlphas[flight.userId] = roomFlightAlpha(flight, age)
	end
	if roomPanel then
		roomPanel.climbs(auraAlphas, time, frameBudget)
	end
end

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
local STRIKE_TIER: { [string]: number } = {}
for index, tier in Scoring.Tiers do
	STRIKE_TIER[tier.name] = math.min(index, 6)
end

local function setClimb(
	altitude: number,
	count: number,
	popped: boolean,
	lift: number,
	seconds: number?,
	tier: string?,
	startsAt: number?
)
	targetAltitude, balloons = altitude, count
	local level = if lift > 0 then TIER_LEVEL[tier or ""] or 1 else 0
	driftLevel = level
	world.setAltitude(
		altitude,
		seconds,
		if level > 0 then level else nil,
		startsAt,
		if startsAt then altitude - lift else nil,
		if lift > 0 and tier then STRIKE_TIER[tier] else nil
	)
	if popped then
		world.shake()
	end
	local expired = startsAt ~= nil
		and workspace:GetServerTimeNow() - startsAt
			>= (if Screen.reduceMotion then STILL_SECONDS - Config.CenterGlideSeconds else seconds or 0)
	mascot.setCount(count, popped, if expired then 0 else level)
end

local function updateStats()
	home.update(profile, info)
	Multiplayer.refresh(info)
	if hud then
		hud.stats(score)
		hud.progress(roundNumber, roundTotal, balloons, lastTier, revealedHistory)
	end
end

-- Screen-space reward effects share one overlay across reveals.
local burst = Screen.frame(overlays, {
	Name = "TrueNoillirkBurst",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BackgroundColor3 = Color3.fromHex("#FFE7A0"),
	Visible = false,
	ZIndex = 40,
})
local function trueNoillirkBurst(
	tier: string,
	payload: { [string]: any },
	view: typeof(Reveal.create(phaseLayer, {})),
	beforeArrival: boolean?
)
	local TierFx = require(script.TierFx)
	local duration = TierFx.duration(tier)
	if not duration then
		return
	end

	local isTrue = tier == "True Noillirk"
	local finalSolo = payload.kind == "Solo" and payload.finished
	local function current(): boolean
		return phase == "Reveal" and promptId == payload.promptId and view.root.Parent ~= nil
	end

	local function showArrival()
		if beforeArrival then
			view.reveal()
		end
		if isTrue then
			mascot.crown(true)
		end
	end

	local function play()
		if not current() then
			return
		end
		local compact = payload.kind == "Party"
		local started = TierFx.play(burst, tier, payload.room, payload.round, {
			compact = compact,
			current = current,
			origin = function()
				local size = burst.AbsoluteSize
				return burst.AbsolutePosition + Vector2.new(size.X * 0.5, 0) + mascot.position()
			end,
			climax = function()
				showArrival()
				if isTrue then
					Sounds.play("sting")
				end
			end,
			title = view.rewardTitle,
			secondsAvailable = if finalSolo or compact
				then payload.endsAt - workspace:GetServerTimeNow()
				else nil,
		})
		if not started then
			-- A replay rebuilds the reveal and resets the crown, but its reward has already played.
			showArrival()
		end
	end

	if beforeArrival then
		-- The last solo reveal switches to Results as soon as its ascent ends.
		task.delay(math.max(0, payload.endsAt - workspace:GetServerTimeNow() - duration - 0.1), play)
	else
		play()
	end
end

local function clearPrompt(fadeCard: boolean?)
	revealToken += 1
	ascentAt, driftStart, localAscentSeconds = nil, nil, 0
	primeAscentSeconds = nil
	owner = nil
	table.clear(roomFlights)
	table.clear(auraAlphas)
	roomPanel.climbs(auraAlphas, 0, frameBudget)
	takeoverPill.Visible = false
	sky.stop()
	world.takeover(false)
	mascot.crown(false)
	if closingRound then
		closingRound.destroy()
		closingRound = nil
	end
	if roundView then
		if fadeCard and roundView.retire() then
			closingRound = roundView
		else
			roundView.destroy()
		end
		roundView = nil
	end
	revealView, waitingUpdate = nil, nil
	for _, child in phaseLayer:GetChildren() do
		if
			child ~= home.root
			and child ~= ruler.root
			and (not closingRound or child ~= closingRound.root)
		then
			child:Destroy()
		end
	end
end

local function clearClimb()
	playersOpen = false
	emoteBar.root.Visible = false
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
	if roomPanel then
		roomPanel.set({})
	end
end

local function goHome()
	if leaving then
		return
	end
	leaving = true
	paused = false
	closeModal()
	world.cancelAscent()
	mascot.cancelFlight()
	clearPrompt()
	clearClimb()
	layout()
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
local playersToggle = Screen.button(hudLayer, "Players", function()
	playersOpen = not playersOpen
	if playersOpen and roundView then
		roundView.releaseFocus()
	end
	layout()
end, {
	Name = "PlayersToggle",
	AnchorPoint = Vector2.new(1, 0),
	Size = UDim2.fromOffset(80, 44),
	Visible = false,
})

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
		openSettings,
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
	local metrics = Screen.measure(gui)
	local width, height = metrics.width, metrics.height
	if width <= 0 or height <= 0 then
		return
	end
	local gearX, barY, contentY = metrics.gearX, metrics.barY, metrics.top
	settingsGear.Position = UDim2.fromOffset(gearX, barY)
	Screen.slim(settingsGear, height < 480 or game:GetService("UserInputService").TouchEnabled, 4)
	for _, layer in { safe, overlays, settingsLayer } do
		layer.Position = UDim2.fromOffset(0, contentY)
		layer.Size = UDim2.new(1, 0, 0, height)
	end
	Shop.resize(metrics)
	local origin = gui.AbsolutePosition - art.AbsolutePosition + Vector2.new(0, contentY)
	local left, right = metrics.padding, metrics.padding
	local top, bottom = 8, metrics.padding
	local keyboard = roundView ~= nil and Screen.keyboardHeight > 0
	typingPerch = nil
	local showPlayers = hud ~= nil and inParty
	local compactPlayers = showPlayers and (not Round.sideBySide(width) or height < 480)
	if not compactPlayers then
		playersOpen = false
	end
	playersToggle.Visible = compactPlayers
	playersToggle.Text = if playersOpen then "Close" else "Players"
	local stackPlayers = playersOpen and width < 580
	local panelW = if stackPlayers then width - left - right else math.min(250, width - left - right)
	local playWidth = if playersOpen and not stackPlayers then width - panelW - right else width
	local playerHeight = if stackPlayers then math.clamp(height - 415, 120, 190) else 0
	local playerTop = top + 150
	-- The ruler (and the side-by-side players panel beside it) keeps clear of Roblox's Captures toolbar.
	local rulerPlace = AltitudeBar.placement(
		width,
		left,
		right,
		if showPlayers and not compactPlayers then panelW + 10 else 0
	)
	if rulerPlace.side == "Left" and width > height and not (showPlayers and not compactPlayers) then
		rulerPlace = { side = "Right", offset = right, reserve = AltitudeBar.width(width) }
	end
	local rulerRight = if rulerPlace.side == "Right" then rulerPlace.offset else right
	local panelX = math.max(left, width - (if compactPlayers then right else rulerRight + 102) - panelW)
	local center, scale = height * 0.54, 1
	local bandY = top
	local contentTop = top + 50
	if phase == "Home" then
		center, scale = home.layout(
			width,
			height,
			left,
			top,
			right,
			bottom,
			if metrics.free >= 148 then gearX - 8 else nil,
			barY - contentY,
			mascot.showcaseBounds(false, true)
		)
	elseif hud then
		local hudBottom = hud.layout(width, left, top, right)
		bandY = if hudBottom == 0 and not showPlayers then 1 else math.max(44, hudBottom) + 7
		emoteBar.layout(width, bandY + 2, compactPlayers)
		playersToggle.Position = UDim2.new(1, -right, 0, bandY + 6)
		if showPlayers and width < 900 then
			bandY += if compactPlayers then 62 else 78
		end
		local firstRow = bandY + REVEAL_ROW
		takeoverPill.Position = UDim2.new(0.5, (left - right) / 2, 0, firstRow)
		takeoverPill.Size = UDim2.fromOffset(math.max(1, width - left - right - 8), 25)
		local stage = firstRow + (if takeoverPill.Visible then REVEAL_ROW else 0)
		if compactPlayers then
			playerTop = math.max(stage, hudBottom + 69)
			if stackPlayers then
				stage = playerTop + playerHeight + 8
			end
		end
		local typing = keyboard and height - Screen.keyboardHeight < stage + 155
		local showRuler = not typing and not playersOpen
		hud.typing(typing, width)
		ruler.root.Visible = showRuler
		playersToggle.Visible = compactPlayers and not typing
		emoteBar.root.Visible = showPlayers and not typing
		contentTop = stage
		if roundView then
			-- Keep the open room drawer clear of both the question and the submit row.
			roundView.root.Size = UDim2.new(0, playWidth, 1, 0)
			roundView.root.Interactable = not playersOpen
			center, scale = roundView.layout(
				playWidth,
				height,
				left,
				bottom,
				right,
				stage,
				if showRuler then rulerPlace.reserve else 0,
				if showPlayers and not compactPlayers then panelX else nil
			)
			local bounds = mascot.showcaseBounds(false)
			if typing and metrics.free >= 140 then
				scale = math.min(scale, 42 / bounds.Height, (metrics.free - 64) / bounds.Width)
				local x = math.clamp(width / 2, metrics.barStart + 40, gearX - 48)
				typingPerch = Vector2.new(
					origin.X + x - art.AbsoluteSize.X / 2,
					origin.Y - contentY + barY + 22 - (bounds.Min.Y + bounds.Max.Y) * scale / 2
				)
			end
			perchClearance = bounds.Max.Y * scale + 12
		elseif revealView then
			revealView.root.Size = UDim2.new(0, playWidth, 1, 0)
			revealView.layout(playWidth, height, top, bottom, stage)
			center, scale = Round.fit(height, bottom, firstRow)
		end
		local rulerBottom = height
			- (if keyboard then Screen.keyboardHeight else bottom)
			- (if roundView then 100 else 0)
		local rulerTop = if showPlayers
			then math.max(stage, hudBottom + 86)
			elseif hudBottom == 0 then 6
			else stage
		ruler.layout(width, right, rulerTop, rulerBottom - rulerTop, rulerPlace)
	end
	mascot.layout(scale, phase == "Home")
	if not roundView then
		mascot.perch(
			origin.X + (width - art.AbsoluteSize.X) / 2,
			Config.CenterGlideSeconds,
			if revealView then origin.Y + center else nil
		)
	end
	if roomPanel then
		roomPanel.root.Visible = showPlayers and (not compactPlayers or playersOpen)
		if roomPanel.root.Visible then
			roomPanel.root.BackgroundTransparency = if compactPlayers then 0 else 0.15
			roomPanel.layout(
				panelX,
				playerTop,
				panelW,
				if stackPlayers
					then playerHeight
					else height - playerTop - bottom - (if compactPlayers then 0 else 96)
			)
		end
	end
	-- The launch ring sits on the pet's paws, scaled with the mascot.
	world.layout(origin.Y + center, art.AbsoluteSize.Y, origin.Y + bandY, hud ~= nil and not keyboard, scale)
	notice.Position = UDim2.new(0.5, 0, 0, contentTop)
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
	clearPrompt(sameClimb and nextPhase == "Reveal" and payload.promptId == promptId)
	if nextPhase ~= "Round" then
		world.dim(false)
		ruler.dim(false)
	end
	world.gateLabels(nextPhase ~= "Reveal")
	if not sameClimb then
		clearClimb()
		if nextPhase == "Home" or nextPhase == "Round" then
			world.reset()
		end
	end

	phase, room, promptId = nextPhase, newRoom, payload.promptId or ""
	-- Emotes belong to multiplayer rooms only, never the lobby or a solo climb.
	inParty = climbing and payload.kind == "Party"
	emoteBar.root.Visible = inParty
	playersOpen = false
	home.root.Visible = phase == "Home"
	if phase == "Home" then
		info, score = payload, 0
		setClimb(0, 3, false, 0)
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
		local lift = payload.lift or 0
		if phase == "Reveal" then
			localAscentSeconds = if lift > 0
				then (if (payload.ascentSeconds or 0) > 0
					then payload.ascentSeconds
					else World.climbDuration(lift))
				else 0
			primeAscentSeconds = if payload.ascentSeconds == 0 then nil else localAscentSeconds
			ascentAt = payload.ascentAt
				or (
					if payload.kind == "Party"
						then payload.endsAt - Config.RevealSeconds + Config.CenterGlideSeconds
						elseif (payload.ascentSeconds or 0) > 0 then payload.endsAt - localAscentSeconds
						else payload.endsAt - 0.4 + Config.CenterGlideSeconds
				)
		end
		local startsAt = ascentAt
		-- Milestone Feather bonuses the server credited for this answer (only Reveal payloads carry any): the ruler
		-- flashes and pops each one the moment the climb passes it.
		ruler.bonus(payload.landmarkBonus)
		local ascentDuration = if Screen.reduceMotion then 0 else localAscentSeconds
		local remainingAscent = if startsAt and ascentDuration > 0
			then math.max(0, startsAt + ascentDuration - workspace:GetServerTimeNow())
			else 0
		if phase == "Round" or remainingAscent > 0 then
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
		-- The world uses the shared ignition time while the mascot glides from its live perch.
		setClimb(
			payload.altitude,
			payload.balloons,
			payload.popped == true,
			lift,
			ascentDuration,
			payload.tier,
			if lift > 0 then startsAt else nil
		)
		if phase == "Round" then
			local view = Round.create(
				phaseLayer,
				payload,
				toggle("boosts", function()
					openShop("Boosts")
				end),
				function()
					return not paused
						and not leaving
						and not playersOpen
						and not settingsModal
						and not Shop.isOpen()
				end,
				function(open)
					local dimmed = open and phase == "Round" and not leaving
					world.dim(dimmed)
					ruler.dim(dimmed)
				end
			)
			-- Above the altitude ruler (ZIndex 2): on portrait phones the answer dock stays on top of it.
			view.root.ZIndex = 3
			roundView = view
			view.theme(profile.equippedTheme or "Parchment")
			view.mascotFrame(profile.equippedMascot)
		else
			local view = Reveal.create(phaseLayer, payload, remainingAscent > 0)
			-- The full-screen dim sits below the HUD and the reveal text.
			view.root.ZIndex = 3
			revealView = view
			startTakeover(payload, localAscentSeconds)
			if remainingAscent > 0 then
				if payload.tier and payload.kind == "Solo" and payload.finished then
					trueNoillirkBurst(payload.tier, payload, view, true)
				end
				local token = revealToken
				task.delay(remainingAscent, function()
					if revealToken ~= token or phase ~= "Reveal" then
						return
					end
					revealedHistory = tierHistory
					lastTier = payload.lastTier or payload.tier
					if hud then
						hud.progress(roundNumber, roundTotal, balloons, lastTier, revealedHistory)
					end
					if payload.tier and (payload.kind ~= "Solo" or not payload.finished) then
						trueNoillirkBurst(payload.tier, payload, view)
					end
					view.reveal()
				end)
			elseif payload.tier then
				trueNoillirkBurst(payload.tier, payload, view)
			end
		end
	elseif phase == "Results" then
		local rematch = payload.settings :: RunSettings.Settings
		Results.create(
			phaseLayer,
			payload,
			goHome,
			if payload.daily or payload.ranked
				then nil
				else function()
					join(payload.kind, rematch)
				end,
			overlays
		)
	end
	updateStats()
	layout()
end

observe(UserInputService.InputBegan:Connect(function(input: InputObject)
	if
		(input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB)
		and (settingsModal or modal or Shop.isOpen())
	then
		dismiss()
	end
end))
local viewportConnection: RBXScriptConnection? = nil
local function bindCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	end
	layout()
end
-- A tap blurs the TextBox before Activated. Hold the last keyboard bounds
-- until the tap completes so the button cannot move away from the finger.
local keyboardRevision = 0
local function keyboardChanged()
	keyboardRevision += 1
	local revision = keyboardRevision
	local function commit()
		if revision ~= keyboardRevision or not gui.Parent then
			return
		end
		local size = if UserInputService.OnScreenKeyboardVisible
			then UserInputService.OnScreenKeyboardSize.Y
			else 0
		if size ~= Screen.keyboardHeight then
			Screen.keyboardHeight = size
			overlays:SetAttribute("KeyboardHeight", size)
		end
		layout()
	end
	if not UserInputService.OnScreenKeyboardVisible or UserInputService.OnScreenKeyboardSize.Y <= 0 then
		task.delay(0.24, commit)
	else
		commit()
	end
end
for _, property in { "OnScreenKeyboardVisible", "OnScreenKeyboardSize", "OnScreenKeyboardPosition" } do
	observe(UserInputService:GetPropertyChangedSignal(property):Connect(keyboardChanged))
end
observe(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera))
observe(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
observe(art:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
observe(GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout))
bindCamera()
observe(Remotes.State.OnClientEvent:Connect(show))
observe(Remotes.Profile.OnClientEvent:Connect(function(value: { [string]: any })
	local previousMascot = profile.equippedMascot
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
	if phase == "Home" or (roundView and profile.equippedMascot ~= previousMascot) then
		layout()
	end
	emoteBar.mascot(profile.equippedMascot or "Capybara")
	ruler.pet(profile.equippedMascot)
	emoteBar.set(profile.emoteBar)
	if roundView then
		roundView.theme(profile.equippedTheme or "Parchment")
		if profile.equippedMascot ~= previousMascot then
			roundView.mascotFrame(profile.equippedMascot)
		end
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
	if viewportConnection then
		viewportConnection:Disconnect()
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	clearClimb()
	sky.destroy()
	world.destroy()
	overlayGui:Destroy()
	settingsGui:Destroy()
	art:Destroy()
end)

applyPreferences()
show("Home", info)
Remotes.Sync:FireServer()
