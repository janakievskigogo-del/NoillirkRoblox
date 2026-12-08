--!strict
-- Noillirk lobby: one idle screen over the pond clearing. Nothing here starts a round by itself; the
-- player picks a mode and presses BEGIN ASCENT (solo) or PLAY MULTIPLAYER (rooms).

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local RunSettings = require(Shared.RunSettings)
local Theme = require(Shared.Theme)
local Topics = require(Shared.Topics)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Toolbar = require(script.Parent.Toolbar)

type Actions = {
	solo: () -> (),
	multiplayer: () -> (),
	help: () -> (),
	sound: () -> (),
	shop: () -> (),
	mode: (string) -> (),
}

local Home = {}
local GAP = 12 -- px between the dock's pills and between each of its rows
local PILL_HEIGHT = 44
local COMING_SOON = { "Coming soon.", "Coming soon..", "Coming soon..." }
local DOT_INTERVAL = 0.45
local CLOSE_OVERLAP = 18 -- px of the Coming soon X that overlaps the card's top-right corner

local function shadowed(label: TextLabel)
	label.TextStrokeTransparency = 0.35
	label.TextStrokeColor3 = Theme.LobbyNavy
end

function Home.create(parent: GuiObject, actions: Actions, overlayParent: Instance)
	local root = Screen.frame(parent, { Name = "Home", Size = UDim2.fromScale(1, 1) })

	local closeRanked: (() -> ())? = nil
	local function openRanked()
		if closeRanked or not root.Visible or not parent.Visible then
			return
		end
		local modal = Screen.frame(overlayParent, {
			Name = "RankedComingSoon",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.PanelDeep,
			BackgroundTransparency = 0.35,
			Active = true,
			ZIndex = 8,
		})
		local card = Screen.panel(modal, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -32, 0, 100),
			BackgroundColor3 = Theme.Slate,
			ZIndex = 3,
		})
		Ui.make("UISizeConstraint", { MaxSize = Vector2.new(320, 100), Parent = card })
		local label = Screen.label(card, if Screen.reduceMotion then COMING_SOON[3] else COMING_SOON[1], {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			Font = Theme.Title,
			MaxTextSize = 24,
		})
		local dismiss: TextButton = Ui.make("TextButton", {
			Name = "Dismiss",
			Size = UDim2.fromScale(1, 1),
			Text = "",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Active = true,
			ZIndex = 2,
			Parent = modal,
		})
		local elapsed = 0
		local dots = RunService.Heartbeat:Connect(function(dt)
			local message = COMING_SOON[3]
			if not Screen.reduceMotion then
				elapsed = (elapsed + dt) % (DOT_INTERVAL * #COMING_SOON)
				message = COMING_SOON[math.floor(elapsed / DOT_INTERVAL) + 1]
			end
			if label.Text ~= message then
				label.Text = message
			end
		end)
		local function close()
			if closeRanked ~= close then
				return
			end
			closeRanked = nil
			dots:Disconnect()
			modal:Destroy()
		end
		closeRanked = close
		dismiss.Activated:Connect(close)
		-- Perched on the card's top-right corner: the X's bottom-left overlaps the corner by CLOSE_OVERLAP px
		-- and the rest sits outside (26px out still fits the 27.5px side margin of a 375px viewport).
		local button = Screen.button(card, "X", close, {
			Name = "Close",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(1, -CLOSE_OVERLAP, 0, CLOSE_OVERLAP),
			Size = UDim2.fromOffset(Theme.MinTouch, Theme.MinTouch),
			BackgroundColor3 = Color3.fromHex("#64748B"),
			BackgroundTransparency = 0.5,
			TextColor3 = Color3.fromHex("#94A3B8"),
			ZIndex = 4,
		})
		button.Destroying:Once(function()
			if Screen.pressed == button then
				Screen.pressed = nil
			end
		end)
		modal.Destroying:Once(function()
			if closeRanked == close then
				closeRanked = nil
				dots:Disconnect()
			end
		end)
	end
	local function closeIfHidden()
		if closeRanked and (not root.Visible or not parent.Visible) then
			closeRanked()
		end
	end
	root:GetPropertyChangedSignal("Visible"):Connect(closeIfHidden)
	local parentVisibility = parent:GetPropertyChangedSignal("Visible"):Connect(closeIfHidden)
	root.Destroying:Once(function()
		parentVisibility:Disconnect()
		if closeRanked then
			closeRanked()
		end
	end)

	local help = Toolbar.control(root, "Help", actions.help)
	local left = Screen.frame(root, { Name = "LobbyShop" })
	local pill = Screen.panel(left, { BackgroundColor3 = Theme.LobbyNavy }, Theme.LobbyCyan)
	Ui.corner(20).Parent = pill
	Toolbar.symbol(pill, "Feather", Theme.Gold, UDim2.new(0, 18, 0.5, 0))
	local balance = Screen.label(pill, "", {
		Size = UDim2.new(1, -38, 1, 0),
		Position = UDim2.fromOffset(32, 0),
		Font = Theme.Mono,
		MaxTextSize = 14,
	})
	local shop = Screen.button(left, "SHOP", actions.shop, { Name = "Shop" })
	Screen.buttonColors(shop, Theme.LobbyCoral, Color3.new(1, 1, 1))
	local sound, updateSound = Toolbar.sound(root, actions.sound)
	sound.AnchorPoint = Vector2.new(1, 0)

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
	local subtitle = Screen.label(root, "", {
		Name = "ModeSubtitle",
		AnchorPoint = Vector2.new(0.5, 0),
		Font = Theme.Mono,
		MaxTextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
	})
	shadowed(subtitle)

	local dock = Screen.frame(root, { Name = "LobbyActions", AnchorPoint = Vector2.new(0.5, 1) })
	local pills = Screen.row(dock, PILL_HEIGHT)
	local pillButtons: { [string]: TextButton } = {}
	local pillList: { GuiObject } = {}
	for _, mode in { "Daily", "Ranked", "Classic" } do
		local action = if mode == "Ranked"
			then openRanked
			else function()
				actions.mode(mode)
			end
		local button = Screen.button(pills, string.upper(mode), action, { Name = mode })
		pillButtons[mode] = button
		table.insert(pillList, button)
	end
	Screen.columns(pills, pillList, GAP)
	local solo = Screen.button(
		dock,
		"▲ BEGIN ASCENT ▲",
		actions.solo,
		{ Name = "BeginAscent", Font = Theme.Title }
	)
	Screen.buttonColors(solo, Theme.LobbyCoral, Color3.new(1, 1, 1))
	local multi = Screen.button(dock, "PLAY MULTIPLAYER", actions.multiplayer, {
		Name = "PlayMultiplayer",
		Font = Theme.Title,
		BackgroundColor3 = Theme.LobbyNavy,
	})
	local stats =
		Screen.label(dock, "", { Font = Theme.Mono, MaxTextSize = 13, TextColor3 = Color3.new(1, 1, 1) })
	shadowed(stats)

	local current: RunSettings.Settings = RunSettings.defaults()
	local dailyOn = false
	local daily: { [string]: any } = {}
	local function paintMode(selection: RunSettings.Settings?, dailySelected: boolean?)
		current = selection or current
		if dailySelected ~= nil then
			dailyOn = dailySelected
		end
		local active = if dailyOn then "Daily" else "Classic"
		for mode, button in pillButtons do
			local on = mode == active
			Screen.buttonColors(
				button,
				if on then Theme.LobbyCyan else Theme.LobbyNavy,
				if on then Theme.LobbyNavy else Theme.InkOnDark
			)
		end
		if dailyOn then
			local status = if daily.done
				then "DONE · NEXT AT 00:00 UTC"
				elseif (daily.round or 0) > 0 then `RESUME AT {math.min(daily.round + 1, 7)}/7`
				else "SAME 7 PROMPTS FOR EVERYONE"
			subtitle.Text = `DAILY · {status}`
			return
		end
		local length = `{if current.length == 0 then 7 else current.length} PROMPTS`
		local topic = string.upper(Topics.Labels[current.topic] or "All Topics")
		subtitle.Text = `{string.upper(active)} · {string.upper(current.scoring)} · {length} · {topic}`
	end

	return {
		root = root,
		sound = updateSound,
		selection = paintMode,
		update = function(profile: { [string]: any }, _info: { [string]: any })
			balance.Text = Screen.format(profile.feathers or 0)
			daily = profile.daily or {}
			paintMode()
			stats.Text = `BEST {Screen.format(profile.bestAltitude or 0)}m · WINS {Screen.format(
				profile.totalWins or 0
			)}`
		end,
		layout = function(
			width: number,
			height: number,
			leftInset: number,
			topInset: number,
			rightInset: number,
			bottom: number,
			gearX: number,
			barY: number,
			barRight: number,
			mascotBounds: Rect
		): (number, number)
			local usable = width - leftInset - rightInset
			local compact = height < 520
			local pillWidth = math.clamp(usable * 0.22, 92, 130)
			left.Size = UDim2.fromOffset(pillWidth + 6 + 70, 44)
			left.Position = UDim2.fromOffset(leftInset, topInset)
			pill.Size, pill.Position = UDim2.fromOffset(pillWidth, 44), UDim2.fromOffset(0, 0)
			shop.Size, shop.Position = UDim2.fromOffset(70, 44), UDim2.fromOffset(pillWidth + 6, 0)
			local controlsFit = barRight - gearX >= 152
			local controlsRight = if controlsFit then barRight - 4 else width - rightInset
			local controlsY = if controlsFit then barY else topInset
			sound.Position = UDim2.fromOffset(controlsRight, controlsY)
			help.Position = UDim2.fromOffset(controlsRight - 96, controlsY)

			local centerX = (leftInset - rightInset) / 2
			local narrow = usable < 640
			-- On narrow screens the title drops below the balance + SHOP row.
			local logoTop = topInset + (if narrow then 52 else 0)
			local logoHeight = if compact then 44 elseif narrow then 58 else 84
			logo.Position = UDim2.new(0.5, centerX, 0, logoTop)
			logo.Size = UDim2.fromOffset(
				math.min(usable - (if narrow then 0 else 2 * (pillWidth + 90)), 520),
				logoHeight
			)
			subtitle.Position = UDim2.new(0.5, centerX, 0, logoTop + logoHeight)
			subtitle.Size = UDim2.fromOffset(math.min(usable, 440), 20)

			local dockHeight = PILL_HEIGHT + GAP + 50 + GAP + 44 + GAP + 20
			local dockWidth = math.min(usable, 420)
			dock.Size = UDim2.fromOffset(dockWidth, dockHeight)
			dock.Position = UDim2.new(0.5, centerX, 1, -bottom)
			local soloTop = PILL_HEIGHT + GAP
			local multiTop = soloTop + 50 + GAP
			solo.Position, solo.Size = UDim2.fromOffset(0, soloTop), UDim2.new(1, 0, 0, 50)
			multi.Position, multi.Size = UDim2.fromOffset(0, multiTop), UDim2.new(1, 0, 0, 44)
			stats.Position, stats.Size = UDim2.fromOffset(0, multiTop + 44 + GAP), UDim2.new(1, 0, 0, 20)

			local mascotTop = logoTop + logoHeight + 24
			local mascotBottom = height - bottom - dockHeight - 10
			local space = math.max(0, mascotBottom - mascotTop)
			local scale =
				math.min(1.2, math.max(0, usable - 20) / mascotBounds.Width, space / mascotBounds.Height)
			local center = mascotTop + space / 2 - (mascotBounds.Min.Y + mascotBounds.Max.Y) * scale / 2
			return center, scale
		end,
	}
end

return Home
