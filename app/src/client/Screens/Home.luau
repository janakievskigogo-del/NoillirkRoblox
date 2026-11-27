--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Toolbar = require(script.Parent.Toolbar)

type Actions = {
	party: () -> (),
	solo: () -> (),
	help: () -> (),
	settings: () -> (),
	sound: () -> (),
	shop: () -> (),
	cosmetics: () -> (),
	upcoming: (string) -> (),
}

local Home = {}

function Home.create(parent: Instance, actions: Actions)
	local root = Screen.frame(parent, { Name = "Home", Size = UDim2.fromScale(1, 1) })
	local top = Screen.frame(root, { Name = "LobbyToolbar", AnchorPoint = Vector2.new(1, 0) })
	local shop = Screen.button(top, "SHOP", actions.shop)
	Screen.accent(shop, Theme.Gold)
	local pill = Screen.panel(top, { BackgroundColor3 = Theme.Slate }, Theme.GoldEdge)
	Ui.corner(20).Parent = pill
	local coins = Screen.label(pill, "", {
		Size = UDim2.new(1, -10, 1, 0),
		Position = UDim2.fromOffset(5, 0),
		Font = Theme.Mono,
		MaxTextSize = 14,
	})
	local sound, updateSound = Toolbar.sound(top, actions.sound)
	local gear = Toolbar.control(top, "Settings", actions.settings)
	local wardrobe = Toolbar.control(top, "Wardrobe", actions.cosmetics)
	local help = Toolbar.control(top, "Help", actions.help)
	local icons = { sound, gear, wardrobe, help }

	local rail = Screen.frame(root, { Name = "LobbyRail" })
	local cards: { TextButton } = {}
	local cardText: { Frame } = {}
	local limitedTime: TextLabel? = nil
	for i, entry in
		{
			{ "Limited", "LIMITED", "GLITCH DROP" },
			{ "Trade", "TRADE", "SWAP SKINS" },
			{ "Inventory", "INVENTORY", "YOUR SKINS" },
			{ "Leaderboard", "LEADERBOARD", "TOP CLIMBERS" },
		}
	do
		local key = entry[1]
		local button = Screen.button(
			rail,
			"",
			if key == "Inventory"
				then actions.cosmetics
				else function()
					actions.upcoming(key)
				end,
			{ Name = key, BackgroundColor3 = Theme.Slate }
		)
		cards[i] = button
		Toolbar.symbol(button, key, Theme.Gold, UDim2.new(0, 22, 0.5, 0))
		local copy =
			Screen.frame(button, { Position = UDim2.fromOffset(42, 8), Size = UDim2.new(1, -47, 1, -16) })
		cardText[i] = copy
		Screen.label(
			copy,
			entry[2],
			{ TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 17), MaxTextSize = 15 }
		)
		Screen.label(copy, entry[3], {
			Position = UDim2.fromOffset(0, 18),
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 15),
			MaxTextSize = 12,
			TextColor3 = Theme.Gold,
		})
		if i == 1 then
			local badge = Screen.label(copy, "NEW!", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.fromOffset(36, 16),
				BackgroundTransparency = 0,
				BackgroundColor3 = Theme.Orange,
				TextColor3 = Theme.Ink,
				MaxTextSize = 11,
			})
			Ui.corner(3).Parent = badge
			limitedTime = Screen.label(copy, "", {
				Position = UDim2.fromOffset(0, 37),
				Size = UDim2.new(1, 0, 0, 17),
				TextXAlignment = Enum.TextXAlignment.Left,
				Font = Theme.Mono,
				MaxTextSize = 13,
			})
		end
	end

	local compactClock = Screen.label(rail, "", {
		Name = "GlitchDropCountdown",
		Position = UDim2.new(0, 0, 1, 1),
		Size = UDim2.new(1, 0, 0, 17),
		Font = Theme.Mono,
		TextColor3 = Theme.Ink,
		MaxTextSize = 12,
	})
	local logo = Screen.frame(root, { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0) })
	Screen.label(logo, "NOILLIRK", {
		Font = Theme.Title,
		Position = UDim2.fromOffset(3, 4),
		Size = UDim2.fromScale(1, 1),
		MaxTextSize = 84,
		TextColor3 = Theme.Slate,
	})
	Screen.label(
		logo,
		"NOILLIRK",
		{ Font = Theme.Title, Size = UDim2.fromScale(1, 1), MaxTextSize = 84, TextColor3 = Theme.Gold }
	)

	local dock = Screen.scroll(root, UDim2.new(1, -24, 0, 204))
	dock.Name = "LobbyActions"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(690, 271), Parent = dock })
	local party =
		Screen.button(dock, "", actions.party, { Name = "PlayOnline", BackgroundColor3 = Theme.SlateRaised })
	Screen.label(party, "PLAY ONLINE", {
		Font = Theme.Title,
		Position = UDim2.fromScale(0, 0.13),
		Size = UDim2.fromScale(1, 0.48),
		TextColor3 = Theme.Mint,
	})
	local climbing = Screen.label(party, "", {
		Position = UDim2.fromScale(0, 0.61),
		Size = UDim2.fromScale(1, 0.28),
		Font = Theme.Mono,
		MaxTextSize = 14,
	})
	local ranked = Screen.button(dock, "RANKED 1V1", function()
		actions.upcoming("Ranked")
	end, { Font = Theme.Title, BackgroundColor3 = Theme.SlateRaised })
	local solo = Screen.button(dock, "▲ BEGIN ASCENT ▲", actions.solo, { Font = Theme.Title })
	Screen.accent(solo, Theme.Gold)
	local strip = Screen.row(dock, 44)
	local stats = Screen.label(dock, "", { Font = Theme.Mono, MaxTextSize = 14 })
	local stripButtons: { GuiObject } = {}
	for _, item in
		{
			{ "CREATE PARTY", "CreateParty" },
			{ "JOIN PARTY", "JoinParty" },
			{ "CODE", "Code" },
			{ "SHOP", "Shop" },
		}
	do
		local key = item[2]
		table.insert(
			stripButtons,
			Screen.button(
				strip,
				item[1],
				if key == "Shop"
					then actions.shop
					else function()
						actions.upcoming(key)
					end
			)
		)
	end
	Screen.columns(strip, stripButtons)

	local previousMinute = -1
	local clock = limitedTime :: TextLabel
	local function updateTime()
		local minutes =
			math.max(0, math.ceil((Config.LimitedDropEndsUtc - workspace:GetServerTimeNow()) / 60))
		if minutes ~= previousMinute then
			previousMinute = minutes
			clock.Text = `{minutes // 1440}D {minutes // 60 % 24}H {minutes % 60}M`
			compactClock.Text = "GLITCH DROP · " .. clock.Text
		end
	end
	updateTime()

	return {
		root = root,
		sound = updateSound,
		updateTime = updateTime,
		update = function(profile: { [string]: any }, info: { [string]: any })
			coins.Text = `{Screen.format(profile.coins or 0)} Sky Coins`
			stats.Text = `BEST {Screen.format(profile.bestAltitude or 0)}m · WINS {Screen.format(
				profile.totalWins or 0
			)}`
			climbing.Text = `{Screen.format(info.climbing or 0)} climbing`
		end,
		layout = function(
			width: number,
			height: number,
			left: number,
			topInset: number,
			right: number,
			bottom: number
		): (number, number)
			local usable = width - left - right
			local narrow = width < 700
			local compact = height < 520
			local splitToolbar = usable < 351
			local coinWidth = if splitToolbar
				then math.min(122, usable - 82)
				else math.clamp(usable - 264, 82, 126)
			local toolbarHeight = if splitToolbar then 94 else 44
			top.Size = UDim2.fromOffset(if splitToolbar then 194 else 258 + coinWidth, toolbarHeight)
			top.Position = UDim2.new(1, -right, 0, topInset)
			shop.Size, shop.Position = UDim2.fromOffset(58, 44), UDim2.fromOffset(0, 0)
			pill.Size, pill.Position = UDim2.fromOffset(coinWidth, 44), UDim2.fromOffset(64, 0)
			for i, icon in icons do
				icon.Position = UDim2.fromOffset(
					(if splitToolbar then 0 else 70 + coinWidth) + (i - 1) * 48,
					if splitToolbar then 50 else 0
				)
			end

			local railY = topInset + (if narrow then toolbarHeight + 8 else 8)
			rail.Size = UDim2.fromOffset(if narrow then 194 else 156, if narrow then 44 else 262)
			rail.AnchorPoint = Vector2.new(if narrow then 0.5 else 0, 0)
			rail.Position = if narrow
				then UDim2.new(0.5, (left - right) / 2, 0, railY)
				else UDim2.fromOffset(left, railY)
			for i, button in cards do
				button.Position = if narrow
					then UDim2.fromOffset((i - 1) * 50, 0)
					else UDim2.fromOffset(0, if i == 1 then 0 else 83 + (i - 2) * 61)
				button.Size = if narrow
					then UDim2.fromOffset(44, 44)
					else UDim2.fromOffset(156, if i == 1 then 75 else 53)
				cardText[i].Visible = not narrow
			end

			local contentOffset = if narrow then (left - right) / 2 else (left - right + 166) / 2
			compactClock.Visible = narrow
			local logoTop = if narrow then railY + 63 else topInset + 48
			local logoHeight = if compact then 50 elseif narrow then 65 else 94
			logo.Position = UDim2.new(0.5, contentOffset, 0, logoTop)
			logo.Size = UDim2.fromOffset(math.min(if narrow then usable else usable - 166, 610), logoHeight)
			local cardHeight = if narrow then 52 else 65
			local ascentY = if narrow then 2 * (cardHeight + 6) else cardHeight + 6
			local totalHeight = ascentY + 127
			local dockHeight = math.min(
				totalHeight,
				math.max(92, height - bottom - logoTop - logoHeight - (if compact then 4 else 75))
			)
			dock.Size = UDim2.fromOffset(math.min(if narrow then usable else usable - 166, 690), dockHeight)
			dock.Position = UDim2.new(0.5, contentOffset, 1, -bottom)
			dock.AutomaticCanvasSize = Enum.AutomaticSize.None
			dock.CanvasSize = UDim2.fromOffset(0, totalHeight)
			dock.ScrollingEnabled = dockHeight < totalHeight
			party.Position, ranked.Position =
				UDim2.fromOffset(0, 0),
				if narrow then UDim2.fromOffset(0, cardHeight + 6) else UDim2.new(0.5, 3, 0, 0)
			party.Size = if narrow then UDim2.new(1, -5, 0, cardHeight) else UDim2.new(0.5, -6, 0, cardHeight)
			ranked.Size = party.Size
			solo.Position, solo.Size = UDim2.fromOffset(0, ascentY), UDim2.new(1, -5, 0, 51)
			stats.Position, stats.Size = UDim2.fromOffset(0, ascentY + 54), UDim2.new(1, -5, 0, 22)
			strip.Position, strip.Size = UDim2.fromOffset(0, ascentY + 79), UDim2.new(1, -5, 0, 44)

			local mascotTop = logoTop + logoHeight
			local mascotBottom = height - bottom - dockHeight
			local space = mascotBottom - mascotTop
			return math.max(mascotTop + 18, mascotBottom - math.max(20, space * 0.2)),
				math.clamp(space / 150, 0.28, 1)
		end,
	}
end

return Home
