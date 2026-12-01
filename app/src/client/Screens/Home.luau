--!strict
-- Noillirk lobby: one idle screen over the pond clearing. Nothing here starts a round by itself; the
-- player picks a mode and presses BEGIN ASCENT (solo) or PLAY MULTIPLAYER (rooms).

local GuiService = game:GetService("GuiService")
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
	settings: () -> (),
	sound: () -> (),
	shop: () -> (),
	mode: (string) -> (),
}

local Home = {}
local GAP = 12 -- px between the dock's pills and between each of its rows

local function shadowed(label: TextLabel)
	label.TextStrokeTransparency = 0.35
	label.TextStrokeColor3 = Theme.LobbyNavy
end

function Home.create(parent: Instance, actions: Actions)
	local root = Screen.frame(parent, { Name = "Home", Size = UDim2.fromScale(1, 1) })

	-- Topbar row: settings gear right after Roblox's own [Roblox][Menu][Chat][Mic] icons, and the
	-- how-to-play + sound buttons flush in the top-right corner. Balance + SHOP sit below the strip.
	local gear = Toolbar.control(root, "Settings", actions.settings)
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
	local pills = Screen.row(dock, 44)
	local pillButtons: { [string]: TextButton } = {}
	local pillList: { GuiObject } = {}
	for _, mode in { "Daily", "Classic" } do
		local button = Screen.button(pills, string.upper(mode), function()
			actions.mode(mode)
		end, { Name = mode })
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
			bottom: number
		): (number, number)
			local usable = width - leftInset - rightInset
			local compact = height < 520
			local pillWidth = math.clamp(usable * 0.22, 92, 130)
			-- TopbarInset is the free strip between Roblox's left and right core icons; centre our 44px
			-- icons on the same row as Roblox's (they share the strip's height and bottom margin).
			local bar = GuiService.TopbarInset
			local barY = if bar.Height >= 44
				then bar.Max.Y - 44 - math.max(0, (bar.Height - 44) / 2 - 5)
				else 6
			local barLeft = if bar.Width > 0 then bar.Min.X + 8 else leftInset + 210
			local barRight = if bar.Width > 0 then bar.Max.X else width - rightInset
			gear.Size, gear.Position = UDim2.fromOffset(44, 44), UDim2.fromOffset(barLeft, barY)
			left.Size = UDim2.fromOffset(pillWidth + 6 + 70, 44)
			left.Position = UDim2.fromOffset(leftInset, topInset)
			pill.Size, pill.Position = UDim2.fromOffset(pillWidth, 44), UDim2.fromOffset(0, 0)
			shop.Size, shop.Position = UDim2.fromOffset(70, 44), UDim2.fromOffset(pillWidth + 6, 0)
			-- 44px help button, 8px gap, then the 44px sound button flush in the corner.
			sound.Position = UDim2.fromOffset(barRight - 4, barY)
			help.Size, help.Position = UDim2.fromOffset(44, 44), UDim2.fromOffset(barRight - 4 - 96, barY)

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

			local pillHeight = if compact then 38 else 44
			-- Four separated rows: DAILY | CLASSIC, BEGIN ASCENT, PLAY MULTIPLAYER, then BEST / WINS.
			local dockHeight = pillHeight + GAP + 50 + GAP + 44 + GAP + 20
			local dockWidth = math.min(usable, 420)
			dock.Size = UDim2.fromOffset(dockWidth, dockHeight)
			dock.Position = UDim2.new(0.5, centerX, 1, -bottom)
			pills.Position, pills.Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, pillHeight)
			local soloTop = pillHeight + GAP
			local multiTop = soloTop + 50 + GAP
			solo.Position, solo.Size = UDim2.fromOffset(0, soloTop), UDim2.new(1, 0, 0, 50)
			multi.Position, multi.Size = UDim2.fromOffset(0, multiTop), UDim2.new(1, 0, 0, 44)
			stats.Position, stats.Size = UDim2.fromOffset(0, multiTop + 44 + GAP), UDim2.new(1, 0, 0, 20)

			local mascotTop = logoTop + logoHeight + 24
			local mascotBottom = height - bottom - dockHeight - 10
			local space = mascotBottom - mascotTop
			return math.max(mascotTop + 30, mascotBottom - math.max(24, space * 0.25)),
				math.clamp(space / 150, 0.32, 1.2)
		end,
	}
end

return Home
