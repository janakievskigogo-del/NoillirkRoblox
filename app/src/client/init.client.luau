--!strict

local GroupService = game:GetService("GroupService")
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
local Arrival = require(script.Arrival)
local Crown = require(script.Crown)
local Mascot = require(script.Mascot)
local MascotSpectacle = require(script.MascotSpectacle)
local Preview = require(script.Preview)
local Screen = require(script.Screen)
local Shop = require(script.Shop)
local Skin = require(script.Skin)
local SkyTakeover = require(script.SkyTakeover)
local Sounds = require(script.Sounds)
local Hatch = require(script.Screens.Hatch)
local Home = require(script.Screens.Home)
local DuelState = require(script.Screens.DuelState)
local DuelWindow = require(script.Screens.DuelWindow)
local DuelArena = require(script.Screens.DuelArena)
local duel: any = DuelState.new()
local DotsMenu = require(script.Screens.DotsMenu)
local DoubleTimer = require(script.Screens.DoubleTimer)
local Market = require(script.Screens.Market)
local RewardsWindow = require(script.Screens.Rewards)
local Leaders = require(script.Screens.Leaders)
local Music = require(script.Music)
local Rewards = require(Shared.Rewards)
-- The 3 dots, the Rewards window and the friend invite.
local rewards: any = { at = 0 }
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
local Welcome = require(script.Screens.Welcome)
local Ranked = require(Shared.Ranked)
local RankedUi = require(script.Screens.RankedUi)
local RankInfo = require(script.Screens.RankInfo)
local World = require(script.World)
local Ui = require(script.Ui)
local EmoteBar = require(script.EmoteBar)
local RoomPanel = require(script.RoomPanel)
local Kit = require(script.Spectacles.Kit)

local player = Players.LocalPlayer
-- Every box is framed in the material of the place the pet is in. Set before any screen is built.
Screen.skin = Skin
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
local preferences: Settings.Values = { music = 70, sfx = 100, reduceMotion = false, tradeRequests = true }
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
-- Where the pet stands on the answer result's board (offset from the middle, height) once its climb is over.
local resultPerch: Vector2? = nil
local resultAt = 0
local function revealSettled(): boolean
	return workspace:GetServerTimeNow() >= resultAt
end
local modal: Frame? = nil
local refreshRankInfo: ((any, any) -> ())? = nil
local rankFocus: TextButton? = nil
local settingsModal: Frame? = nil
-- The opening drop and the first-visit welcome board. `done` once the lobby has arrived.
local opening: any = { done = false, drop = nil, board = nil, welcomed = false }
-- The Cracked Egg: `games` is how cracked this screen shows it (nil before the profile loads), `hatched` one step
-- past the last crack. `scene` ends the crack or the hatch that is playing.
opening.games, opening.hatched, opening.scene = nil, Config.EggGames + 1, nil
function opening.locked(): boolean
	return opening.games ~= nil and opening.games < opening.hatched
end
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
	if modal or Shop.isOpen() then
		Sounds.instead("ui_modal_close")
	end
	if duel.window or duel.confirming then
		duel.window, duel.confirming, duel.tick = false, false, nil
		topbar.Interactable = true
		Screen.pressed = nil
	end
	if refreshRankInfo then
		refreshRankInfo = nil
		topbar.Interactable = true
		Screen.pressed = nil
	end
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
	if rankFocus then
		GuiService.SelectedObject = rankFocus
		rankFocus = nil
	end
end

local function startOverlay()
	closeModal()
	Sounds.instead("ui_modal_open")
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
	-- During a climb a new player may still use the hints and skips their rewards gave them.
	local guest = opening.locked()
	if guest and not (tab == "Boosts" and phase == "Round") then
		duel.notice("Hatch your egg to open the shop.")
		return
	end
	startOverlay()
	if roundView then
		roundView.releaseFocus()
	end
	Shop.open(tab, if phase == "Round" then { roomId = room, promptId = promptId } else nil, guest)
end

local function openMultiplayer()
	startOverlay()
	local context: Multiplayer.Context = {
		info = info,
		profile = profile,
		lastCode = lastCode,
		guest = opening.locked(),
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
			duel.coding = os.clock()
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

-- Set once the world exists: the place name's sign.
local placeSign: (boolean) -> () = function(_shown: boolean) end

Shop.build(overlays, function()
	closeModal()
	if roundView then
		roundView.focus()
	end
end, function(hidden: boolean)
	-- The full-screen shop sits over the live scenery, so everything else steps aside.
	phaseLayer.Visible, mascotLayer.Visible, hudLayer.Visible = not hidden, not hidden, not hidden
	placeSign(not hidden)
end)

local function closeSettings()
	local rules = settingsLayer:FindFirstChild("Rules")
	if rules then
		rules:Destroy()
	end
	if settingsModal then
		Sounds.instead("ui_modal_close")
		settingsModal:Destroy()
		settingsModal, refreshSettings = nil, nil
		Toolbar.settingsOpen(false)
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
		local rules = settingsLayer:FindFirstChild("Rules")
		if rules then
			rules:Destroy()
			settingsModal.Visible = true
		else
			closeSettings()
		end
		return
	end
	if duel.window or duel.confirming then
		duel.back()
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
		Sounds.press("ui_modal_close")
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

-- final: false while a slider is still held.
local changeSetting: (Settings.Key, any, boolean) -> ()
-- The sound button of a climb silences everything, and brings back what was on.
toggleSound = function()
	local on = preferences.sfx > 0 or preferences.music > 0
	if on then
		rewards.heard = { sfx = preferences.sfx, music = preferences.music }
	end
	local heard = rewards.heard or { sfx = 100, music = 70 }
	for _, key in { "sfx", "music" } do
		changeSetting(key :: Settings.Key, if on then 0 else heard[key], true)
	end
	if not on then
		Sounds.play("ui_toggle_on")
	end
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
	-- One window at a time: the rewards make room.
	if rewards.view or rewards.top then
		closeModal()
	end
	rewards.dots.close()
	Sounds.instead("ui_modal_open")
	settingsModal, refreshSettings = Settings.open(
		settingsLayer,
		preferences,
		changeSetting,
		closeSettings,
		function()
			-- The rules lie over the settings and close back to them.
			local rules: Frame
			Sounds.instead("ui_modal_open")
			rules = Info.open(settingsLayer, function()
				rules:Destroy()
				if settingsModal then
					settingsModal.Visible = true
				end
			end)
			rules.Name = "Rules"
			if settingsModal then
				settingsModal.Visible = false
			end
		end
	)
	Toolbar.settingsOpen(true)
	overlays.Interactable, phaseLayer.Interactable, hudLayer.Interactable = false, false, false
	if roundView then
		roundView.releaseFocus()
	end
end

local settingsGear = Toolbar.control(topbar, "Settings", openSettings)
rewards.dots = DotsMenu.create(topbar, {
	{
		key = "Rewards",
		words = "REWARDS",
		icon = "gift",
		go = function()
			rewards.open()
		end,
	},
	{
		key = "Trading",
		words = "TRADING",
		icon = "swap",
		go = function()
			duel.market()
		end,
	},
}, function()
	-- The dots first close a window that is open.
	if settingsModal or modal then
		dismiss()
		return true
	end
	return false
end)
rewards.timer = DoubleTimer.create(topbar)
local function openRankInfo()
	if
		phase ~= "Home"
		or modal
		or settingsModal
		or overlays:FindFirstChild("Modal") -- the independent season claim
		or Shop.isOpen()
		or not phaseLayer.Interactable
	then
		return
	end
	local trigger = Screen.pressed
	local focused = GuiService.SelectedObject ~= nil
	startOverlay()
	if focused and trigger then
		rankFocus = trigger
	end
	topbar.Interactable = false
	local window, refresh = RankInfo.open(overlays, player.UserId, closeModal, rankFocus ~= nil)
	modal, refreshRankInfo = window, refresh
	refresh(profile.ranked, info)
end
local home = Home.create(phaseLayer, {
	openRanked = function()
		if
			phase == "Home"
			and not modal
			and not settingsModal
			and not Shop.isOpen()
			and phaseLayer.Interactable
			and not overlays:FindFirstChild("Modal")
		then
			duel.trigger = if GuiService.SelectedObject then Screen.pressed else nil
			duel.action("open")
		end
	end,
	openRankInfo = openRankInfo,
	solo = toggle("solo", beginAscent),
	multiplayer = toggle("multiplayer", openMultiplayer),
	shop = toggle("shop", function()
		openShop()
	end),
	top = function()
		rewards.leaders()
	end,
	invite = function()
		rewards.invite()
	end,
	mode = function(mode: string)
		dailySelected = mode == "Daily"
		local nextSelection = table.clone(selection)
		if nextSelection.length == 0 then
			nextSelection.length = 7
		end
		applySelection(nextSelection)
	end,
	hatch = function()
		opening.hatch()
	end,
}, settingsLayer)
-- The name sign makes room for the ropes of an open window.
observe(phaseLayer:GetPropertyChangedSignal("Interactable"):Connect(function()
	home.sign(phaseLayer.Interactable or not opening.done or opening.board ~= nil)
end))
function duel.market()
	if phase ~= "Home" or modal or settingsModal or Shop.isOpen() or not phaseLayer.Interactable then
		return
	end
	if opening.locked() then
		home.nudge("TRADING")
		return
	end
	duel.trading.open()
end
duel.cues = require(script.Cues)
duel.trading = require(script.Trading).new({
	overlay = function()
		startOverlay()
		return overlays
	end,
	opened = function(window)
		modal = window
	end,
	close = closeModal,
	hide = function()
		phaseLayer.Visible, mascotLayer.Visible = false, false
	end,
	free = function()
		return phase == "Home" and not modal and phaseLayer.Interactable
	end,
	lobby = function()
		return phase == "Home" and not leaving
	end,
	owned = function()
		return profile.ownedMascots or {}
	end,
	requests = function()
		return preferences.tradeRequests
	end,
	switchRequests = function()
		changeSetting("tradeRequests", not preferences.tradeRequests, true)
	end,
	waiting = function(number)
		rewards.dots.count("Trading", number)
	end,
	notice = function(message)
		duel.notice(message)
	end,
})

-- ---- The Rewards window. The server says how long this player has played today; the seconds since are counted here.
function rewards.seconds(): number
	local record = rewards.record
	if not record then
		return 0
	end
	local now = workspace:GetServerTimeNow()
	if Rewards.today(now) ~= record.day then
		return math.min(now % 86400, os.clock() - rewards.at)
	end
	return record.seconds + os.clock() - rewards.at
end
function rewards.receive(value: { [string]: any })
	if value.rewards then
		rewards.record, rewards.at = Rewards.read(value.rewards), os.clock()
	end
	home.friends(value.friends or 0)
	rewards.sync()
	if rewards.view then
		rewards.view.refresh()
	end
end
-- Seconds of 2x Feathers left.
function rewards.double(): number
	local record = rewards.record
	return if record then math.max(0, record.double - (os.clock() - rewards.at)) else 0
end
-- What waits, on the 3 dots. They belong to the lobby.
function rewards.sync()
	local waiting = RewardsWindow.marks(
		rewards.record,
		rewards.seconds(),
		workspace:GetServerTimeNow(),
		Config.GroupId ~= 0
	)
	rewards.dots.count("Rewards", waiting.playtime + waiting.daily + waiting.community)
	rewards.dots.lock(opening.locked())
	local shown = phase == "Home" and phaseLayer.Visible and not opening.board and duel.mode == "Closed"
	if rewards.dots.root.Visible ~= shown then
		if not shown then
			rewards.dots.close()
		end
		rewards.dots.root.Visible = shown
	end
end
function rewards.open(tab: string?)
	if
		phase ~= "Home"
		or modal
		or settingsModal
		or Shop.isOpen()
		or not phaseLayer.Interactable
		or overlays:FindFirstChild("Modal")
	then
		return
	end
	if not rewards.record then
		duel.notice("Your rewards are still loading. Try again in a moment.")
		return
	end
	startOverlay()
	local group = Config.GroupId
	local view = RewardsWindow.open(overlays, {
		record = function()
			return rewards.record
		end,
		seconds = rewards.seconds,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		claim = function(action, value)
			Remotes.Rewards:FireServer(action, value)
		end,
		community = group ~= 0,
		like = function()
			duel.notice("Thank you! Press the thumbs up on Noillirk's Roblox page.")
		end,
		member = function(answer)
			task.spawn(function()
				local ok, roles = pcall(function()
					return GroupService:GetRolesInGroupAsync(player.UserId, group)
				end)
				answer(ok and type(roles) == "table" and roles.IsMember == true)
			end)
		end,
		join = function(answer)
			task.spawn(function()
				local ok, status = pcall(function()
					return GroupService:PromptJoinAsync(group)
				end)
				answer(
					ok
						and (
							status == Enum.GroupMembershipStatus.Joined
							or status == Enum.GroupMembershipStatus.AlreadyMember
						)
				)
			end)
		end,
		favourite = function(answer)
			task.spawn(function()
				local service = game:GetService("AvatarEditorService")
				local ok = pcall(function()
					service:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
				end)
				if ok then
					answer(service.PromptSetFavoriteCompleted:Wait() == Enum.AvatarPromptResult.Success)
				end
			end)
		end,
		wallet = home.wallet,
		feathers = function()
			return profile.feathers or 0
		end,
	}, closeModal, tab)
	modal, rewards.view = view.shade, view
	view.shade.Destroying:Once(function()
		if rewards.view == view then
			rewards.view = nil
		end
	end)
end
-- The TOP 100 boards; the last ones that came are kept for the next look.
function rewards.leaders()
	if
		phase ~= "Home"
		or modal
		or settingsModal
		or Shop.isOpen()
		or not phaseLayer.Interactable
		or overlays:FindFirstChild("Modal")
	then
		return
	end
	local from = GuiService.SelectedObject
	startOverlay()
	rewards.boards = rewards.boards or {}
	local view = Leaders.open(overlays, {
		userId = player.UserId,
		pet = function()
			return profile.equippedMascot or "Capybara"
		end,
		season = function()
			return Ranked.secondsLeft(workspace:GetServerTimeNow())
		end,
		ask = function(board)
			Remotes.Tops:FireServer("open", board)
		end,
		boards = rewards.boards,
	}, closeModal)
	modal, rewards.top = view.shade, view
	view.shade.Destroying:Once(function()
		if rewards.top == view then
			rewards.top = nil
		end
		-- A gamepad goes back to the square it came from.
		if from and from:IsDescendantOf(game) then
			GuiService.SelectedObject = from
		end
	end)
end
observe(Remotes.Tops.OnClientEvent:Connect(function(kind: string, board: string, message: any)
	if kind == "board" then
		rewards.boards = rewards.boards or {}
		rewards.boards[board] = Leaders.read(message)
		if rewards.top then
			rewards.top.refresh(board)
		end
	end
end))
observe(Remotes.Rewards.OnClientEvent:Connect(function(kind: string, list: { any })
	if kind ~= "paid" then
		return
	end
	local daily = false
	for _, entry in list do
		daily = daily or entry.key == "day"
	end
	Sounds.play(if daily then "daily_streak" else "feathers_award")
	if rewards.view then
		rewards.view.paid(list)
	end
	for _, entry in list do
		-- The daily egg: show who was in it.
		if entry.pet and phase == "Home" and (rewards.view or not modal) then
			startOverlay()
			modal = Market.done(overlays, { got = { entry.pet }, gave = {} }, closeModal, "DAY 7 EGG")
		end
	end
end))
-- + on the friend boost: Roblox's own invite window.
function rewards.invite()
	if rewards.inviting then
		return
	end
	rewards.inviting = true
	task.spawn(function()
		local social = game:GetService("SocialService")
		local ok = pcall(function()
			if social:CanSendGameInviteAsync(player) then
				social:PromptGameInvite(player)
			else
				error("no invites")
			end
		end)
		if not ok then
			duel.notice("You can't send invites right now.")
		end
		task.wait(1)
		rewards.inviting = false
	end)
end
-- Every frame; what waits is counted once a second.
function rewards.step(dt: number)
	rewards.dots.update(dt)
	local lobby = phase == "Home"
	rewards.timer.update(
		if Shop.isOpen()
				or duel.arena
				or opening.board
				or lobby and (not rewards.dots.root.Visible or rewards.dots.isOpen())
			then 0
			else rewards.double(),
		lobby,
		modal ~= nil or settingsModal ~= nil,
		if lobby then rewards.dots.root.Position else UDim2.new(),
		if hud then hud.root else nil
	)
	home.covered(rewards.view ~= nil or rewards.top ~= nil)
	if rewards.top then
		rewards.top.step(dt)
	end
	if rewards.view then
		rewards.view.step(dt)
	end
	rewards.wait = (rewards.wait or 0) - dt
	if rewards.wait <= 0 then
		rewards.wait = 1
		rewards.sync()
		-- A new day: ask for the new record.
		local record = rewards.record
		if
			record
			and phase == "Home"
			and Rewards.today(workspace:GetServerTimeNow()) ~= record.day
			and os.clock() > (rewards.look or 0)
		then
			rewards.look = os.clock() + 10
			Remotes.Rewards:FireServer("look")
		end
	end
end

local function rankVisibility()
	if refreshRankInfo and (not home.root.Visible or not phaseLayer.Visible) then
		local visible = phaseLayer.Visible
		rankFocus = nil
		closeModal()
		phaseLayer.Visible = visible
	end
end
observe(home.root:GetPropertyChangedSignal("Visible"):Connect(rankVisibility))
observe(phaseLayer:GetPropertyChangedSignal("Visible"):Connect(rankVisibility))
observe(phaseLayer:GetPropertyChangedSignal("Visible"):Connect(rewards.sync))
applySelection = function(selected: RunSettings.Settings)
	selection = selected
	home.selection(selection, dailySelected)
end
home.selection(selection)

local ruler = AltitudeBar.create(phaseLayer, function()
	layout()
end)
local emoteBar = EmoteBar.create(hudLayer, function(muted: boolean)
	duel.muted = muted
end)
local emotesMuted = false
local roomPanel: any = nil
local playersOpen = false
local inParty = false
local localStage = Screen.frame(mascotLayer, { Name = "LocalStage", Size = UDim2.fromScale(1, 1) })
local mascot = Mascot.create(localStage)
mascot.champion(Crown.of(player.UserId))
observe(player:GetAttributeChangedSignal("Crown"):Connect(function()
	mascot.champion(Crown.of(player.UserId))
end))

-- Room under the HUD for the location's sign.
local function signRow(): number
	return if Screen.cell() == 3 then 52 else 37
end
-- Where the capybara's and the egg's feet are under their centre, at the default stage scale.
local CAPYBARA_PAWS = 43
local function pawsAt(padded: number, below: number): number
	local id = profile.equippedMascot or "Capybara"
	if Catalog.isEgg(id) then
		return below * Catalog.mascot(id).stageScale / Config.DefaultMascotStageScale
	end
	return if id == "Capybara" then below else padded
end
local takeoverPill = Screen.panel(hudLayer, {
	Name = "TakeoverOwner",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.new(1, -32, 0, 25),
	BackgroundColor3 = Theme.Slate,
	Interactable = false,
	Visible = false,
	SkinOptions = { deco = 0, cell = 2, outset = 5 },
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
duel.noticeLimit = Ui.make("UISizeConstraint", { MaxSize = Vector2.new(440, 38), Parent = notice })
local noticeText = Screen.label(notice, "", {
	Size = UDim2.new(1, -28, 1, 0),
	Position = UDim2.fromOffset(14, 0),
	MaxTextSize = 16,
	TextColor3 = Theme.Gold,
})
local noticeId = 0
-- At the top of the screen, or over the name sign of an open window so that none of the sign shows behind it.
function duel.seatNotice()
	local panel = modal and modal.Parent and modal:FindFirstChild("Panel")
	local sign = panel and panel:FindFirstChild("Sign")
	if sign then
		local middle = sign.AbsolutePosition + sign.AbsoluteSize / 2 - overlays.AbsolutePosition
		local high = math.max(38, sign.AbsoluteSize.Y)
		notice.AnchorPoint = Vector2.new(0.5, 0.5)
		notice.Position = UDim2.fromOffset(math.round(middle.X), math.round(middle.Y))
		notice.Size =
			UDim2.fromOffset(math.max(sign.AbsoluteSize.X, math.min(440, panel.AbsoluteSize.X - 24)), high)
		duel.noticeLimit.MaxSize = Vector2.new(1000, high)
	else
		notice.AnchorPoint = Vector2.new(0.5, 0)
		notice.Position = UDim2.new(0.5, 0, 0, duel.noticeTop or 0)
		notice.Size = UDim2.new(1, -36, 0, 38)
		duel.noticeLimit.MaxSize = Vector2.new(440, 38)
	end
end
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

-- The frames follow the climb; the lobby and everything opened there is in the forest.
local placeAt = 0
local function showPlace(altitude: number)
	local now = os.clock()
	if now >= placeAt then
		placeAt = now + 0.25
		Skin.set(if phase == "Home" then "forest" else Skin.forAltitude(altitude))
		Sounds.bed(World.bed(if phase == "Home" then 0 else altitude))
	end
end
local world = World.create(scene, function(altitude, climb, dt, time, center)
	showPlace(altitude)
	home.tick(dt)
	rewards.step(dt)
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
	if duel.arena then
		duel.arena.update(dt, time, center, age)
	elseif roundView then
		local cardLeft, cardWidth, _, perchTop = roundView.cardBounds()
		local origin = safe.AbsolutePosition - art.AbsolutePosition
		mascot.perch(
			if typingPerch
				then typingPerch.X
				else origin.X + (duel.perchX or cardLeft + cardWidth * 0.08) - art.AbsoluteSize.X / 2,
			if typingPerch then 0 else 0.4,
			if typingPerch then typingPerch.Y else origin.Y + perchTop - perchClearance
		)
		mascot.stand(Screen.skin ~= nil and typingPerch == nil)
	end
	mascot.drift(if duel.arena then 0 else drift)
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
	if duel.guest then
		duel.guest.update(dt, time, duel.beside())
		duel.act()
	end
	renderTakeover(dt, time, age, center)
	if hud then
		hud.altitude(altitude)
		ruler.update(altitude)
	end
	if roundView then
		roundView.update()
	end
	-- Short Fuse burns down with the answer clock.
	mascot.clock(if roundView then roundView.clock() else nil)
	if duel.arena then
		duel.arena.clock(if roundView then roundView.clock() else nil)
	end
	if closingRound and not closingRound.updateFade() then
		closingRound.destroy()
		closingRound = nil
	end
	if revealView then
		revealView.update()
	end
	if duel.tick then
		duel.tick()
	end
	Sounds.loop(
		"queue_loop",
		if duel.window and (duel.mode == "Pending" or duel.mode == "Searching") then 1 else 0,
		0.4
	)
	if duel.trading then
		duel.trading.step()
		if notice.Visible then
			duel.seatNotice()
		end
	end
	if
		duel.window
		and duel.probe
		and phase == "Home"
		and duel.mode ~= "Setup"
		and os.clock() > duel.probe
	then
		duel.probe = os.clock() + 5
		Remotes.Ranked:FireServer(if duel.mode == "Cancelling" then "cancel" else "status")
	end
	if waitingUpdate then
		waitingUpdate()
	end
end)
placeSign = world.placeName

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
		if selected.mascot == "TungTungSahur" then
			duel.cues.tung(cycles, if localAnchor then 1 else 0.5)
		end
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
	duel.trading.refresh()
	Sounds.volume(preferences.sfx / 100)
	Music.volume(preferences.music / 100)
	if hud then
		hud.sound(preferences.sfx > 0 or preferences.music > 0)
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
local pendingSettings: { [string]: any } = {}
local function sendPendingSettings()
	for key, value in pendingSettings do
		Remotes.Settings:FireServer(key, value)
	end
end

changeSetting = function(key, value, final)
	(preferences :: any)[key] = value
	pendingSettings[key] = value
	applyPreferences()
	if not final then
		return
	end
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
	if refreshRankInfo then
		refreshRankInfo(profile.ranked, info)
	end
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
				Sounds.play(duel.cues.tier(tier))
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
	if duel.arena then
		duel.arena.destroy()
		duel.arena = nil
	end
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
	mascot.quiet()
	Sounds.hushEmote()
	duel.climbers, duel.asked = nil, {}
	if duel.guest then
		duel.guest.leave()
	end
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

function opening.close()
	local board = opening.board
	if board then
		opening.board = nil
		settingsGear.Visible = true
		mascotLayer.Parent = art
		mascotLayer.ZIndex = 2
		board.destroy()
		layout()
	end
end

-- Greets a brand-new player once the lobby has arrived and their profile has loaded.
function opening.greet()
	local saved = profile.settings
	if
		not opening.done
		or opening.board
		or opening.welcomed
		or phase ~= "Home"
		or not saved
		or saved.welcomed ~= false
		-- A failed load looks like a new player: never greet a returning one by mistake.
		or not (profile.saving or game:GetService("RunService"):IsStudio())
		or modal
		or settingsModal
		or Shop.isOpen()
	then
		return
	end
	opening.welcomed = true
	local board = Welcome.create(playerGui, player.DisplayName, function()
		opening.close()
		Remotes.Settings:FireServer("welcomed", true)
		if phase == "Home" and not modal then
			openInfo(closeModal)
		end
	end)
	opening.board = board
	settingsGear.Visible = false
	mascotLayer.ZIndex = 3
	mascotLayer.Parent = board.gui
	layout()
end

-- Dresses every screen in the player's pet.
function opening.dress(previous: string?)
	mascot.colors(profile.equippedSkin or Config.Skins[1].id, profile.equippedMascot or "Capybara")
	if phase == "Home" or (roundView and profile.equippedMascot ~= previous) then
		layout()
	end
	ruler.pet(profile.equippedMascot)
end

-- The profile as this screen may show it: a new crack, or the hatched pet, waits for its scene.
function opening.receive(value: { [string]: any })
	local games = value.egg or opening.hatched
	value.realMascot = if Catalog.isEgg(value.equippedMascot) then "Capybara" else value.equippedMascot
	if opening.games == nil or games < opening.games then
		opening.games = games
	end
	if opening.locked() then
		value.equippedMascot = Catalog.eggId(opening.games)
	end
	home.egg(if opening.locked() then opening.games else nil)
end

function opening.play(start: (any) -> () -> (), games: number)
	phaseLayer.Interactable, topbar.Interactable = false, false
	opening.scene = start({
		layer = mascotLayer,
		stage = localStage,
		mascot = mascot,
		home = home,
		swap = function()
			opening.games = games
			profile.equippedMascot = profile.realMascot
			opening.dress()
		end,
		done = function()
			opening.scene = nil
			phaseLayer.Interactable, topbar.Interactable = modal == nil and settingsModal == nil, true
			home.egg(if opening.locked() then opening.games else nil)
			layout()
			opening.tend()
		end,
	})
end

-- Back in the lobby with a finished game behind them: the egg cracks further.
function opening.tend()
	if not opening.locked() or not opening.done or opening.board or opening.scene or phase ~= "Home" then
		return
	end
	local games, from = profile.egg or opening.hatched, opening.games
	if games <= from then
		return
	elseif games >= opening.hatched then
		opening.games = games
		profile.equippedMascot = profile.realMascot
		home.egg(nil)
		opening.dress()
		return
	end
	opening.games = games
	profile.equippedMascot = Catalog.eggId(games)
	home.egg(games)
	opening.dress()
	if not Screen.reduceMotion then
		opening.play(function(context)
			return Hatch.crack(context, from, games)
		end, games)
	end
end

-- OPEN THE EGG. The server unlocks everything; the scene shows it.
function opening.hatch()
	if
		opening.games ~= Config.EggGames
		or opening.scene
		or phase ~= "Home"
		or modal
		or settingsModal
		or not opening.done
	then
		return
	end
	Remotes.Hatch:FireServer()
	opening.play(function(context)
		return Hatch.open(context)
	end, opening.hatched)
end

-- The normal overlay owns input and Back. A cancelled search never calls Leave.
function duel.claim()
	if not opening.done or opening.board then
		return
	end
	-- Last month's ranked rewards: shown once, until the server hears the acknowledgement.
	local claim = profile.seasonClaim
	if claim and claimShown ~= claim.season and not duel.window and duel.room == 0 then
		if refreshRankInfo then
			closeModal()
		end
		claimShown = claim.season
		Sounds.play("season_rewards")
		local shade: Frame
		shade = RankedUi.claim(overlays, claim, function()
			shade:Destroy()
			Remotes.Ranked:FireServer("ack")
		end)
	end
end

function duel.draw()
	local selected = GuiService.SelectedObject ~= nil
	startOverlay()
	topbar.Interactable = false
	duel.window = true
	modal, duel.tick = DuelWindow.open(overlays, duel, player, profile, info, duel.action)
	if selected and modal then
		GuiService.SelectedObject = modal:FindFirstChildWhichIsA("TextButton", true)
	end
end

function duel.close()
	closeModal()
	if duel.trigger and phase == "Home" then
		GuiService.SelectedObject = duel.trigger
	end
	duel.trigger = nil
	duel.claim()
end

function duel.confirm()
	if duel.confirming or leaving then
		return
	end
	local matchedRoom = room
	paused = true
	startOverlay()
	duel.confirming = true
	local shade, body = Screen.modal(overlays, "LEAVE RANKED?", nil, Vector2.new(420, 260))
	modal = shade
	Screen.stack(body, 2, 8)
	Screen.label(
		body,
		"Leaving before the match is decided forfeits it.",
		{ TextWrapped = true, Size = UDim2.new(1, 0, 0, 46) }
	)
	local stay = Screen.button(body, "STAY", duel.back)
	Screen.accent(stay, Theme.Gold)
	Screen.button(body, "LEAVE MATCH", function()
		if room == matchedRoom and duel.confirming and phase ~= "Results" then
			goHome()
		end
	end)
	if GuiService.SelectedObject then
		GuiService.SelectedObject = stay
	end
end

function duel.back()
	if duel.confirming then
		paused = false
		if phase == "Gather" then
			duel.draw()
		else
			resume()
		end
	elseif duel.mode == "Setup" then
		duel.action("close")
	elseif duel.mode == "Results" then
		duel.action("home")
	elseif duel.mode == "Gather" then
		duel.confirm()
	else
		duel.action("cancel")
	end
end

function duel.action(action: string)
	if leaving then
		return
	end
	if action == "again" or action == "home" then
		if duel.mode == "Results" then
			duel.again = action == "again"
			goHome()
		end
		return
	end
	if action == "queue" and not profile.ranked then
		return
	end
	if not DuelState.request(duel, action) then
		return
	end
	if action == "close" then
		duel.close()
		return
	end
	if action == "queue" or action == "cancel" then
		duel.probe = os.clock() + 4
		Remotes.Ranked:FireServer(action)
	end
	duel.draw()
end

observe(Remotes.Ranked.OnClientEvent:Connect(function(kind, entry, reason)
	if kind ~= "queue" or phase ~= "Home" or leaving then
		return
	end
	if duel.mode == "Closed" and not entry then
		return
	end
	if not DuelState.status(duel, entry, reason) then
		return
	end
	if duel.mode == "Closed" then
		duel.close()
		if reason == "idle" or reason == "busy" then
			duel.notice("Could not join Ranked. Please try again.")
		end
	else
		duel.probe = os.clock() + 15
		duel.draw()
	end
end))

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
		if duel.room ~= 0 then duel.confirm else goHome,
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

local function startClimb(topic: string?)
	local view = Hud.create(hudLayer, openPause, toggleSound, topic)
	hud = view
	view.sound(preferences.sfx > 0 or preferences.music > 0)
	ruler.root.Visible = true
	table.insert(
		climbConnections,
		Remotes.Altitude.OnClientEvent:Connect(
			function(roomId: number, list: { any }, eventPrompt: string?, eventPhase: string?)
				if roomId ~= room then
					return
				end
				if duel.arena then
					if eventPrompt == promptId and eventPhase == phase then
						duel.arena.altitude(list)
					end
					return
				end
				ruler.players(list)
				roomPanel.set(list)
				duel.climbers = list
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
			end
		)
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
			if id == promptId and roundView and not duel.arena then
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

-- How far a pet's feet are under its centre at scale 1. BODY_ART pads the capybara's, so it has its own number.
local function pawsBelow(bounds: Rect): number
	return pawsAt(bounds.Max.Y, CAPYBARA_PAWS)
end

duel.hits = require(script.Emotes).hits
duel.guest = require(script.Guest).create(mascotLayer)
duel.asked = {}
-- Where a friend's pet can stand beside the player's own, or nil: on the question or, after the climb, on the result.
function duel.beside(): any
	if
		duel.arena
		or not inParty
		or typingPerch
		or duel.perchX
		or not duel.free
		or not mascot.calm()
		or not (roundView or revealView and revealSettled())
	then
		return nil
	end
	local at, scale, ground = mascot.position(), duel.petScale, pawsBelow(mascot.showcaseBounds(false))
	local feet = at.Y + ground * scale
	local above = mascotLayer.AbsolutePosition.Y
	local bar = emoteBar.root
	-- On the question a visitor to the right stands on the sign and Boosts, never behind them.
	local tabs = if roundView then roundView.tabsTop() else nil
	return {
		x = at.X,
		ground = if duel.beam then mascot.over(duel.beam) else ground,
		scale = scale,
		left = {
			edge = duel.free.left,
			feet = feet,
			top = math.max(
				duel.free.top,
				if bar.Visible then bar.AbsolutePosition.Y + bar.AbsoluteSize.Y - above + 4 else 0
			),
		},
		right = {
			edge = duel.free.right,
			feet = if tabs then math.min(feet, tabs - above + 1) else feet,
			from = duel.free.from,
			top = duel.free.high or duel.free.top,
		},
	}
end
-- Plays the emote that was asked for as soon as everyone in it has stopped climbing.
function duel.act()
	-- One of the player's own and one of the others can wait at the same time.
	local whose = if duel.asked.mine then "mine" else "theirs"
	local asked = duel.asked[whose]
	if not asked then
		return
	end
	if os.clock() > asked.till then
		duel.asked[whose] = nil
		return
	end
	if not mascot.calm() or duel.arena and not duel.arena.pet.calm() then
		return
	end
	local id, mine, hits = asked.emote, asked.mine, duel.hits(asked.emote)
	local arena = duel.arena
	duel.asked[whose] = nil
	if arena then
		local side = if mine then 1 else -1
		local from, to = if mine then mascot else arena.pet, if mine then arena.pet else mascot
		-- Whoever does the emote is in front: it may walk up to the other one.
		localStage.ZIndex = if mine then 2 else 0
		from.emote(id, {
			score = asked.score,
			rival = to,
			side = side,
			ground = if duel.beam then from.over(duel.beam) else nil,
		})
		if hits then
			to.struck(id, { side = side })
		end
		Sounds.emote(id, mine)
		return
	end
	localStage.ZIndex = 1
	local place = duel.beside()
	if mine and hits then
		-- It is thrown at whoever is highest of the others.
		local target = nil
		for _, entry in duel.climbers or {} do
			if entry.userId ~= player.UserId and (not target or entry.altitude > target.altitude) then
				target = entry
			end
		end
		if target and place then
			asked.acts, asked.userId = false, target.userId
			asked.mascot, asked.balloons = target.mascot, nil
			if duel.guest.call(asked, mascot, place) then
				Sounds.emote(id, true)
				return
			end
		end
	end
	if mine then
		mascot.emote(id, {
			score = asked.score,
			side = 1,
			ground = if duel.beam then mascot.over(duel.beam) else nil,
		})
		Sounds.emote(id, true)
	elseif place and duel.guest.call(asked, mascot, place) then
		Sounds.emote(id, false, duel.guest.arrive)
	elseif hits and not duel.guest.busy() then
		-- No room for a visitor: only what it threw arrives.
		mascot.struck(id, { side = 1 })
		Sounds.emote(id, false)
	end
end

local cellSize = 0
layout = function()
	if Screen.cell() ~= cellSize then
		cellSize = Screen.cell()
		Skin.refresh()
	end
	local metrics = Screen.measure(gui)
	local width, height = metrics.width, metrics.height
	if width <= 0 or height <= 0 then
		return
	end
	local gearX, barY, contentY = metrics.gearX, metrics.barY, metrics.top
	settingsGear.Position = UDim2.fromOffset(gearX, metrics.gearY)
	rewards.dots.layout(width - gearX - 44, metrics.gearY)
	rewards.timer.layout(width - gearX - 44, metrics.gearY)
	rewards.sync()
	for _, layer in { safe, overlays, settingsLayer } do
		layer.Position = UDim2.fromOffset(0, contentY)
		layer.Size = UDim2.new(1, 0, 0, height)
	end
	Shop.resize(metrics)
	local origin = gui.AbsolutePosition - art.AbsolutePosition + Vector2.new(0, contentY)
	local left, right = metrics.padding, metrics.padding
	local top, bottom = 8, metrics.padding
	local keyboard = roundView ~= nil and Screen.keyboardHeight > 0
	typingPerch, resultPerch, duel.perchX = nil, nil, nil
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
	local center, scale, homeX = height * 0.54, 1, 0
	local bandY = top
	local contentTop = top + 50
	if phase == "Home" then
		center, scale, homeX = home.layout(
			width,
			height,
			left,
			right,
			bottom,
			metrics.barStart,
			Vector2.new(gearX, metrics.gearY),
			mascot.showcaseBounds(false, true)
		)
	elseif hud then
		local hudBottom = hud.layout(width, left, top, right)
		bandY = if hudBottom == 0 and not showPlayers then 1 else math.max(44, hudBottom) + 7
		if duel.arena then
			bandY = if height < 470 then 50 else 61
		end
		if not duel.arena then
			emoteBar.layout(
				12,
				bandY + 2,
				if height < 470 and width > height
					then width - 12
					else math.min(358, width - (if compactPlayers then 112 else 24)),
				4,
				false,
				height < 470 and width > height
			)
		elseif height < 470 then
			emoteBar.layout(12, bandY + 5, width - 12, 5, true, true)
		elseif width < 580 then
			-- Upright phones: between the altitude and the topic.
			emoteBar.layout(math.floor(width / 2) - 32, 54, width - 8, 5, true, true)
		else
			emoteBar.layout(12, bandY + 7, math.min(374, width - 24), 5, true)
		end
		playersToggle.Position = UDim2.new(1, -right, 0, bandY + 6)
		-- An upright phone gives the question the room of the sign, the pole and the emotes while the keyboard is open.
		local upright = keyboard and not playersOpen and Round.upright(playWidth, height)
		if
			(showPlayers or duel.arena)
			and not (height < 470 and width > height)
			and width < 900
			and not upright
		then
			bandY += 74
		end
		local firstRow = bandY + (if upright then 0 else signRow())
		takeoverPill.Position = UDim2.new(0.5, (left - right) / 2, 0, firstRow)
		takeoverPill.Size = UDim2.fromOffset(math.max(1, width - left - right - 8), 25)
		local stage = firstRow + (if takeoverPill.Visible then 34 else 0)
		if compactPlayers then
			playerTop = math.max(stage, hudBottom + 69)
			if stackPlayers then
				stage = playerTop + playerHeight + 8
			end
		end
		if duel.arena and height < 470 then
			stage = 57
		end
		local typing = keyboard and Round.tight(playWidth, height, stage)
		local showRuler = not typing and not playersOpen and not upright
		hud.typing(typing, width, height)
		local coversRuler = false
		playersToggle.Visible = compactPlayers and not typing and not upright
		emoteBar.root.Visible = (showPlayers or duel.arena ~= nil)
			and not typing
			and not upright
			and not emoteBar.empty()
		-- What a visiting pet has to itself, from the middle of the screen.
		duel.free = {
			left = left - width / 2,
			right = (if showPlayers and not compactPlayers then panelX - 10 else playWidth)
				- (if showRuler and compactPlayers then rulerPlace.reserve else 0)
				- width / 2,
			top = origin.Y + stage,
		}
		if height < 470 and width > height then
			-- Phones held sideways: a visitor to the right goes past the signs in the middle, where it is free further up.
			duel.free.from, duel.free.high = 76, origin.Y + 50
		end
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
				if showPlayers and not compactPlayers then panelX - 10 else nil
			)
			local bounds = mascot.showcaseBounds(false)
			if typing and metrics.free >= 88 and not upright then
				scale = math.min(scale, 42 / bounds.Height, (metrics.free - 12) / bounds.Width)
				local least = metrics.barStart + 40
				local x = math.clamp(width / 2, least, math.max(least, metrics.barEnd - 92))
				typingPerch = Vector2.new(
					origin.X + x - art.AbsoluteSize.X / 2,
					origin.Y - contentY + barY + 22 - (bounds.Min.Y + bounds.Max.Y) * scale / 2
				)
			elseif Screen.skin and not duel.arena then
				-- A tablet's keyboard lifts the board: the pet on it shrinks before its balloons leave the screen.
				local _, _, _, perchTop = roundView.cardBounds()
				local headroom = origin.Y + perchTop - 4
				if upright then
					-- Between the first row of the HUD and the question, left of the prompt counter and Boosts.
					local gap = (playWidth - 160) / 2 - 10
					headroom = perchTop - 56
					scale = math.min(scale, gap / bounds.Width)
					duel.perchX = 8 + gap / 2
				elseif showPlayers and height < 470 and width > height then
					-- With others in the room the pet has to be large enough for its emotes: it uses everything between
					-- Roblox's own buttons and the board.
					headroom = perchTop - 56
					scale = 0.8
				end
				scale =
					math.min(scale, math.max(0.3, headroom / math.max(1, pawsBelow(bounds) - bounds.Min.Y)))
			end
			perchClearance = pawsBelow(bounds) * scale - 1
		elseif revealView then
			revealView.root.Size = UDim2.new(0, playWidth, 1, 0)
			local beam, above, x = revealView.layout(
				playWidth,
				height,
				top,
				bottom,
				stage,
				if showPlayers and not compactPlayers then panelX - 10 else nil
			)
			center, scale = Round.fit(height, bottom, firstRow, 8 * Screen.cell())
			if revealSettled() then
				-- The climb is over: the pet stands on the result's board instead of floating behind the words.
				local bounds = mascot.showcaseBounds(false)
				scale = math.min(scale, (above - 4) / math.max(1, pawsBelow(bounds) - bounds.Min.Y))
				-- Upright, the board covers the height pole: no loose ends stick out beside it.
				coversRuler = Screen.skin ~= nil and height > width and width < 900
				resultPerch = Vector2.new(x - playWidth / 2, beam - pawsBelow(bounds) * scale + 1)
			end
		end
		if duel.arena then
			local cardH = if height < 480 then 73 else math.min(135, math.floor(height * 0.21))
			local cardTop = if height < 480
				then height - bottom - 75 - cardH
				else math.min(height - bottom - 100 - cardH, height * 0.53)
			if roundView then
				local _, _, y = roundView.cardBounds()
				cardTop = y
			end
			duel.arena.layout(width, height, origin, art.AbsoluteSize.X, stage, cardTop, cardH, typing)
			center = (stage + cardTop) / 2
		end
		local rulerBottom = height
			- (if keyboard then Screen.keyboardHeight else bottom)
			- (if roundView then 100 else 0)
		local rulerTop = if showPlayers
			then math.max(stage, hudBottom + 86)
			elseif hudBottom == 0 then 6
			else stage
		ruler.root.Visible = showRuler and not coversRuler
		ruler.layout(width, right, rulerTop, rulerBottom - rulerTop, rulerPlace)
	end
	if waitingUpdate and Screen.skin and duel.room == 0 then
		-- The party board hangs in the middle: the pet waits on top of it.
		local bounds = mascot.showcaseBounds(false)
		local beam = Waiting.beam(height)
		scale = math.min(scale, (beam - 4) / math.max(1, pawsBelow(bounds) - bounds.Min.Y))
		resultPerch = Vector2.new(0, beam - pawsBelow(bounds) * scale + 1)
	end
	mascot.stand(resultPerch ~= nil or Screen.skin ~= nil and roundView ~= nil and typingPerch == nil)
	duel.petScale = scale
	-- The top of the board the pets are on.
	duel.beam = nil
	if roundView then
		local _, _, _, _, beam = roundView.cardBounds()
		duel.beam = origin.Y + beam
	elseif resultPerch then
		duel.beam = origin.Y + resultPerch.Y + pawsBelow(mascot.showcaseBounds(false)) * scale
	end
	if not duel.arena then
		mascot.layout(
			scale,
			phase == "Home" or phase == "Gather" and duel.room ~= 0 or phase == "Results" and duel.room ~= 0
		)
	end
	if opening.board and phase == "Home" then
		-- The pet hops onto the board's top beam. BODY_ART pads its feet, so the capybara rests on its real paws.
		local x, y, tall = opening.board.seat()
		local bounds = mascot.showcaseBounds(false, true)
		local size = math.min(scale, tall / bounds.Height)
		local paws = pawsAt(bounds.Max.Y, 60)
		mascot.layout(size, true)
		mascot.perch(x, 0.6, y - paws * size)
	elseif not roundView and not duel.arena then
		local seat = resultPerch
		mascot.perch(
			origin.X + (width - art.AbsoluteSize.X) / 2 + (if seat then seat.X else homeX),
			Config.CenterGlideSeconds,
			if seat then origin.Y + seat.Y elseif revealView then origin.Y + center else nil
		)
	end
	if roomPanel then
		roomPanel.root.Visible = showPlayers and (not compactPlayers or playersOpen)
		if roomPanel.root.Visible then
			roomPanel.root.BackgroundTransparency = 0
			roomPanel.layout(
				panelX,
				playerTop,
				panelW,
				if stackPlayers
					then playerHeight
					else height - playerTop - bottom - (if compactPlayers
						then 0
						elseif Screen.skin then 122
						else 96)
			)
		end
	end
	-- The launch ring sits on the pet's paws, scaled with the mascot.
	world.layout(origin.Y + center, art.AbsoluteSize.Y, origin.Y + bandY, hud ~= nil and not keyboard, scale)
	duel.noticeTop = contentTop
	duel.seatNotice()
end

local function show(nextPhase: string, payload: { [string]: any })
	if nextPhase == "HomeInfo" then
		info = payload
		if
			duel.mode == "Setup"
			and duel.window
			and profile.ranked
			and profile.ranked.rp >= Ranked.Tiers[#Ranked.Tiers].min
		then
			duel.draw()
		end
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
	-- Rejoining a run skips the rest of the opening.
	if nextPhase ~= "Home" then
		opening.close()
		if opening.drop then
			opening.drop.finish()
		end
		if opening.scene then
			opening.scene()
		end
	end
	if leaving then
		if nextPhase ~= "Home" then
			return
		end
		leaving = false
	end
	if not DuelState.receive(duel, nextPhase, payload, player.UserId) then
		return
	end
	local ranked = duel.room ~= 0
	if ranked then
		duel.payload = payload
	end
	if nextPhase == "Home" and duel.mode ~= "Closed" then
		info = payload
		updateStats()
		if not duel.window then
			duel.draw()
		end
		return
	end
	local newRoom = payload.room or 0
	-- A resent screen, or one joined part-way, stays quiet.
	local heard = `{nextPhase} {newRoom} {payload.promptId}`
	local fresh = heard ~= duel.heard
	local before = phase
	duel.heard = heard
	if payload.code then
		lastCode = payload.code
	end
	local sameClimb = hud ~= nil and newRoom == room and climbing
	if nextPhase ~= "Home" then
		rankFocus = nil
	end
	if not (paused and sameClimb) and not (refreshRankInfo and nextPhase == "Home") then
		paused = false
		closeModal()
	end
	clearPrompt(not ranked and sameClimb and nextPhase == "Reveal" and payload.promptId == promptId)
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
	if not climbing then
		Sounds.turn(false)
	end
	if phase ~= "Home" and duel.coding then
		if os.clock() - duel.coding < 15 then
			Sounds.play("party_code_ok")
		end
		duel.coding = nil
	end
	local function live(): boolean
		return duel.heard == heard and not leaving
	end
	Screen.hideCaptures(phase == "Home")
	-- Emotes belong to multiplayer rooms and ranked matches, never the lobby or a solo climb.
	inParty = climbing and payload.kind == "Party" and not ranked
	emoteBar.root.Visible = inParty or ranked and climbing
	emoteBar.fold()
	playersOpen = false
	home.root.Visible = phase == "Home" or (ranked and not climbing)
	if phase == "Home" then
		info, score = payload, 0
		setClimb(0, 3, false, 0)
	elseif phase == "Gather" or phase == "Queued" then
		score = 0
		setClimb(0, 3, false, 0)
		if ranked then
			if fresh then
				Sounds.play("match_found")
				task.delay(0.9, function()
					if live() then
						Sounds.play("vs_faceoff")
					end
				end)
			end
			duel.draw()
		else
			local count = payload.count or 0
			if not fresh and duel.count and count ~= duel.count then
				Sounds.play(if count > duel.count then "lobby_join" else "lobby_leave")
			end
			duel.count = count
			waitingUpdate = Waiting.create(phaseLayer, phase, payload, goHome)
		end
	elseif climbing then
		if not hud then
			startClimb(
				if ranked
					then payload.category or require(Shared.Topics).Labels[payload.settings.topic]
					else nil
			)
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
		resultAt = workspace:GetServerTimeNow() + remainingAscent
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
		if phase == "Reveal" then
			-- Noillirk Prime swims from cloud to cloud. The server only sends `climb` for it, with a matching length.
			local trips = if Screen.reduceMotion or ranked then nil else payload.climb
			mascot.clouds(trips, promptId, function(): number?
				-- The players panel beside the sky; on phones it only opens over it for a moment.
				local panel = roomPanel and roomPanel.root
				return if panel and panel.Visible
					then panel.AbsolutePosition.X - art.AbsolutePosition.X - art.AbsoluteSize.X / 2
					else nil
			end)
			world.hush(trips ~= nil, profile.equippedMascot == "NoillirkPrime")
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
		if ranked then
			duel.arena = DuelArena.create(phaseLayer, mascotLayer, duel, mascot)
		end
		if fresh and phase == "Round" then
			local quiet = profile.equippedMascot == "NoillirkPrime" -- it climbs in silence
			if
				(sameClimb or before == "Queued" or payload.round == 1)
				and not payload.answered
				and payload.endsAt - workspace:GetServerTimeNow() > (payload.answerDuration or 0) - 4
			then
				duel.cues.round(payload, quiet)
			else
				Sounds.turn(true, quiet)
			end
		elseif fresh and before == "Round" then
			duel.cues.reveal(
				payload,
				remainingAscent,
				not ranked and require(script.TierFx).duration(payload.tier or "") ~= nil,
				if ranked then duel.highlight else nil,
				live
			)
		end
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
					local dimmed = not ranked and open and phase == "Round" and not leaving
					world.dim(dimmed)
					ruler.dim(dimmed)
				end
			)
			-- Above the altitude ruler (ZIndex 2): on portrait phones the answer dock stays on top of it.
			view.root.ZIndex = 3
			roundView = view
			view.mascotFrame(profile.equippedMascot)
		elseif not ranked then
			local view = Reveal.create(phaseLayer, payload, remainingAscent > 0)
			-- The full-screen dim sits below the HUD and the reveal text.
			view.root.ZIndex = 3
			revealView = view
			startTakeover(payload, localAscentSeconds)
			world.dim(remainingAscent <= 0)
			if remainingAscent > 0 then
				-- Noillirk Prime is all over the sky until it lands, so its celebration waits for it (and the server too).
				local early = payload.kind == "Solo" and payload.finished and payload.climb == nil
				if payload.tier and early then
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
					if payload.tier and not early then
						trueNoillirkBurst(payload.tier, payload, view)
					end
					view.reveal()
					world.dim(true)
					resultAt = 0
					layout()
				end)
			elseif payload.tier then
				trueNoillirkBurst(payload.tier, payload, view)
			end
		end
	elseif phase == "Results" and ranked and payload.ranked then
		setClimb(0, 3, false, 0)
		duel.draw()
		if fresh then
			duel.cues.ranked(payload.ranked, live)
		end
	elseif phase == "Results" then
		if fresh then
			duel.cues.results(payload)
		end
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
	if phase == "Home" and duel.again then
		duel.again = false
		duel.action("open")
		duel.action("queue")
	elseif phase == "Home" then
		duel.claim()
		opening.tend()
	end
end

observe(UserInputService.InputBegan:Connect(function(input: InputObject)
	if
		(input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB)
		and (settingsModal or modal or Shop.isOpen() or duel.arena or rewards.dots.isOpen())
	then
		if rewards.dots.isOpen() then
			Sounds.play("ui_back_close")
			rewards.dots.close()
		elseif duel.arena and not settingsModal and not modal then
			Sounds.play("ui_modal_open")
			openPause()
		else
			Sounds.play("ui_back_close")
			dismiss()
		end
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
	opening.receive(value)
	profile = value
	rewards.receive(value)
	if duel.window and phase == "Home" then
		duel.draw()
	end
	local saved = value.settings
	if saved then
		preferences.sfx = if type(saved.sfx) == "number" then saved.sfx else 100
		preferences.music = if type(saved.music) == "number" then saved.music else 70
		preferences.reduceMotion = saved.reduceMotion == true
		preferences.tradeRequests = saved.tradeRequests ~= false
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
	opening.dress(previousMascot)
	emoteBar.set(profile.emoteBar)
	if roundView then
		if profile.equippedMascot ~= previousMascot then
			roundView.mascotFrame(profile.equippedMascot)
		end
	end
	duel.claim()
	updateStats()
	opening.greet()
	opening.tend()
end))
observe(
	Remotes.Emote.OnClientEvent:Connect(
		function(userId: number, id: string, points: number?, pet: string?, skin: string?)
			local mine = userId == player.UserId
			if not hud or not mine and (if duel.room ~= 0 then duel.muted else emotesMuted) then
				return
			end
			if not mine and duel.room == 0 then
				roomPanel.emote(userId, id)
			end
			-- It waits for a climb to end, but not for long.
			duel.asked[if mine then "mine" else "theirs"] = {
				userId = userId,
				emote = id,
				score = points,
				mascot = pet or "Capybara",
				balloons = skin,
				acts = true,
				mine = mine,
				till = os.clock() + 5,
			}
		end
	)
)
function duel.notice(message: string)
	noticeId += 1
	local id = noticeId
	noticeText.Text = message
	Sounds.play(if duel.coding and os.clock() - duel.coding < 15 then "party_code_bad" else "ui_notice")
	duel.coding = nil
	duel.seatNotice()
	notice.Visible = true
	task.delay(3.5, function()
		if notice.Parent and noticeId == id then
			notice.Visible = false
		end
	end)
end
observe(Remotes.Notice.OnClientEvent:Connect(duel.notice))
gui.Destroying:Once(function()
	if opening.drop then
		opening.drop.finish()
	end
	if opening.scene then
		opening.scene()
	end
	opening.close()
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
opening.drop = Arrival.start({
	gui = playerGui:FindFirstChild("NoillirkLoading") :: ScreenGui?,
	world = world,
	top = World.altitudeToPixels(Config.MaxAltitude),
	artwork = { scene, home.root },
	intro = home.intro,
	pose = mascot.enter,
	loaded = function()
		return opening.games ~= nil
	end,
	done = function()
		opening.done = true
		Music.start(preferences.music / 100)
		Sounds.overMusic = Music.dip
		task.delay(0.25, function()
			duel.claim()
			opening.greet()
			opening.tend()
		end)
	end,
})
Remotes.Sync:FireServer()
