--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Topics = require(Shared.Topics)
local RunSettings = require(Shared.RunSettings)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

type Callbacks = {
	party: () -> (),
	solo: (boolean) -> (),
	info: (string) -> (),
	shop: () -> (),
	cosmetics: () -> (),
}

local Home = {}

function Home.create(parent: Instance, settings: RunSettings.Settings, callbacks: Callbacks)
	local root = Screen.frame(parent, { Name = "Home", Size = UDim2.fromScale(1, 1) })
	local titleProps = {
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		MaxTextSize = 84,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0.9, 0, 0, 88),
	}
	local shadow = Screen.label(root, string.upper(Config.GameName), table.clone(titleProps))
	shadow.TextColor3 = Theme.Ink
	local title = Screen.label(root, string.upper(Config.GameName), titleProps)
	local pill = Screen.panel(
		root,
		{ Size = UDim2.fromOffset(104, 25), AnchorPoint = Vector2.new(0.5, 0) },
		Theme.GoldEdge
	)
	local mode = Screen.label(pill, settings.scoring, { MaxTextSize = 15, Size = UDim2.fromScale(1, 1) })
	local wardrobe =
		Screen.button(root, "Your mascot", callbacks.cosmetics, { Size = UDim2.fromOffset(94, 44) })
	local hub = Screen.panel(root, {
		Name = "Hub",
		Position = UDim2.new(0.5, 0, 1, -16),
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.new(1, -28, 0, 322),
	})
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(960, 760), Parent = hub })
	local scroll = Screen.scroll(hub, UDim2.fromScale(1, 1))
	local left = Screen.frame(scroll)
	local right = Screen.frame(scroll)
	Screen.stack(left, nil, 8)
	Screen.stack(right, nil, 8)

	local featured = Screen.panel(left, { Size = UDim2.new(1, 0, 0, 77) }, Theme.GoldEdge)
	featured.BackgroundColor3 = Theme.PanelDeep
	Screen.label(featured, "Today's Climb", {
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 32),
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		MaxTextSize = 25,
	})
	local tags =
		Screen.frame(featured, { Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 42) })
	Screen.columns(tags, {
		Screen.label(tags, Topics.Labels[Topics.featured()], { TextColor3 = Theme.Mint, MaxTextSize = 14 }),
		Screen.label(tags, "LIVE SERVER", { TextColor3 = Theme.MutedOnDark, MaxTextSize = 13 }),
	})

	local stats = Screen.row(left, 61)
	local values: { TextLabel } = {}
	local boxes: { GuiObject } = {}
	for i, caption in { "Players Online", "Best Altitude", "Daily Streak" } do
		local box = Screen.panel(stats, {}, Theme.PanelDeep)
		box.BackgroundColor3 = Theme.PanelDeep
		values[i] = Screen.label(box, "0", {
			Font = Theme.Mono,
			TextColor3 = Theme.Gold,
			Position = UDim2.fromOffset(4, 6),
			Size = UDim2.new(1, -8, 0, 25),
		})
		Screen.label(box, caption, {
			TextColor3 = Theme.MutedOnDark,
			Position = UDim2.fromOffset(4, 34),
			Size = UDim2.new(1, -8, 0, 16),
			MaxTextSize = 13,
		})
		table.insert(boxes, box)
	end
	Screen.columns(stats, boxes)

	local help = Screen.row(left, 44)
	local helpButtons: { GuiObject } = {}
	for _, name in { "Leaderboard", "How to play", "Scoring" } do
		table.insert(
			helpButtons,
			Screen.button(help, name, function()
				callbacks.info(name)
			end)
		)
	end
	Screen.columns(help, helpButtons)

	local scoreRow = Screen.row(right, 62)
	local selectors: { GuiObject } = {}
	local modes: { [string]: TextButton } = {}
	local function refreshMode()
		mode.Text = settings.scoring
		for key, button in modes do
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if key == settings.scoring then Theme.Gold else Theme.Ink
			end
		end
	end
	for _, scoring in { "Crowd", "Rare" } do
		local button = Screen.button(scoreRow, "", function()
			settings.scoring = if scoring == "Crowd" then "Crowd" else "Rare"
			refreshMode()
		end)
		modes[scoring] = button
		Screen.label(
			button,
			scoring,
			{ TextColor3 = Theme.Gold, Position = UDim2.fromOffset(6, 5), Size = UDim2.new(1, -12, 0, 25) }
		)
		Screen.label(
			button,
			if scoring == "Crowd" then "Most popular answer wins" else "Rarest listed answer wins",
			{
				TextColor3 = Theme.MutedOnDark,
				TextWrapped = true,
				MaxTextSize = 13,
				Position = UDim2.fromOffset(7, 31),
				Size = UDim2.new(1, -14, 0, 25),
			}
		)
		table.insert(selectors, button)
	end
	Screen.columns(scoreRow, selectors)
	refreshMode()

	local playRow = Screen.row(right, 44)
	local party = Screen.button(playRow, "Play Party", callbacks.party)
	local solo = Screen.button(playRow, "Play Solo", function()
		callbacks.solo(false)
	end)
	Screen.accent(party, Theme.Mint)
	Screen.accent(solo, Theme.Gold)
	Screen.columns(playRow, { party, solo })

	local endless = Screen.row(right, 44)
	Screen.label(endless, "UNLIMITED", {
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -112, 1, 0),
		MaxTextSize = 17,
	})
	Screen.button(endless, "Play →", function()
		callbacks.solo(true)
	end, { Position = UDim2.new(1, -90, 0, 0), Size = UDim2.fromOffset(90, 44) })

	local topicButtons: { [string]: TextButton } = {}
	local topicRows = { Screen.row(right, 44), Screen.row(right, 0) }
	local topics = { "Classic", "Minecraft", "Football", "NFL", "All" }
	local function refreshTopics()
		for key, button in topicButtons do
			Screen.buttonColors(
				button,
				if settings.topic == key then Theme.Gold else Theme.PanelDeep,
				if settings.topic == key then Theme.Ink else Theme.InkOnDark
			)
		end
	end
	for _, key in topics do
		topicButtons[key] = Screen.button(topicRows[1], Topics.Labels[key], function()
			settings.topic = key
			refreshTopics()
		end)
	end
	refreshTopics()

	local shop = Screen.row(right, 44)
	Screen.columns(shop, {
		Screen.button(shop, "Mascot & Skins", callbacks.cosmetics),
		Screen.button(shop, "Shop", callbacks.shop),
	})

	return {
		root = root,
		update = function(profile: { [string]: any }, info: { [string]: any })
			values[1].Text = Screen.format(info.online or 0)
			values[2].Text = Screen.format(profile.bestAltitude or 0) .. "m"
			values[3].Text = Screen.format(profile.streak or 0)
			party.Text = if info.party then "Join Match" else "Play Party"
			refreshMode()
			refreshTopics()
		end,
		layout = function(width: number, height: number, safe: number, center: number)
			local narrow = width < 640
			local titleHeight = if narrow then 53 else 88
			local top = safe + (if narrow then 2 else 8)
			title.Position = UDim2.new(0.5, 0, 0, top)
			title.Size = UDim2.new(0.9, 0, 0, titleHeight)
			shadow.Position = title.Position + UDim2.fromOffset(3, 3)
			shadow.Size = title.Size
			pill.Position = UDim2.new(0.5, 0, 0, top + titleHeight)
			hub.Size = UDim2.new(
				1,
				-28,
				0,
				math.min(if narrow then 570 else 294, math.floor(height * (if narrow then 0.52 else 0.43)))
			)
			wardrobe.Position = UDim2.new(0.5, 36, 0, math.min(center - 20, height - hub.Size.Y.Offset - 68))
			left.Position = UDim2.fromOffset(10, if narrow then 308 else 10)
			left.Size = if narrow then UDim2.new(1, -24, 0, 198) else UDim2.new(0.42, -16, 0, 276)
			right.Position = if narrow then UDim2.fromOffset(10, 10) else UDim2.new(0.42, 0, 0, 10)
			right.Size = if narrow then UDim2.new(1, -24, 0, 288) else UDim2.new(0.58, -14, 0, 276)
			topicRows[2].Visible = narrow
			topicRows[2].Size = UDim2.new(1, 0, 0, if narrow then 44 else 0)
			local first: { GuiObject } = {}
			local second: { GuiObject } = {}
			for i, key in topics do
				table.insert(if narrow and i > 3 then second else first, topicButtons[key])
			end
			Screen.columns(topicRows[1], first)
			if narrow then
				Screen.columns(topicRows[2], second)
			end
		end,
	}
end

return Home
