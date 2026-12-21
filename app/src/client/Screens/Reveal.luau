--!strict

local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Scoring = require(Shared.Scoring)
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Toolbar = require(script.Parent.Toolbar)
local buildMascot = require(script.Parent.Parent.Mascots)

local Reveal = {}

-- Rarest (left) to most common (right) in Crowd scoring; Rare scoring flips it.
local SPECTRUM_ORDER =
	{ "Grounded", "Treetop", "Kite", "Cloud Nine", "Jet Stream", "Sky High", "True Noillirk" }
local PRISM = {
	Color3.fromHex("#FFD86B"),
	Color3.fromHex("#FFF6D0"),
	Color3.fromHex("#FF9BE3"),
	Color3.fromHex("#9FEFFF"),
}
local TRUE_NAME = "True Noillirk"

local TIER_ICONS: { [string]: { string } } = {
	-- Prismatic Gold Crown with a shooting star on top.
	[TRUE_NAME] = {
		"...#...",
		"..###..",
		"#..#..#",
		"##.#.##",
		"#######",
		"#######",
		".#####.",
	},
	["Sky High"] = {
		"..#.#..",
		".#####.",
		"#######",
		".#####.",
		"..###..",
		".#...#.",
	},
	["Jet Stream"] = {
		"...#...",
		"...#...",
		".#####.",
		"#######",
		"...#...",
		"..###..",
	},
	["Cloud Nine"] = {
		"..###..",
		".#####.",
		"#######",
		"#######",
		".#####.",
	},
	Kite = {
		"...#...",
		"..###..",
		".#####.",
		"..###..",
		"...#...",
		"....#..",
	},
	Treetop = {
		"...#...",
		"..###..",
		".#####.",
		"#######",
		"...#...",
		"...#...",
	},
	Grounded = {
		"...#...",
		"..###..",
		"...#...",
		"#######",
		".#####.",
	},
	Miss = {
		"#.....#",
		".#...#.",
		"..#.#..",
		"...#...",
		"..#.#..",
		".#...#.",
		"#.....#",
	},
}

local function makeFloatingText(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local label = Screen.label(parent, text, props)
	if props.AutomaticSize == Enum.AutomaticSize.X then
		label.TextScaled = false
		label.TextWrapped = false
		label.TextSize = props.MaxTextSize or 16
	end
	label.TextStrokeTransparency = 0.14
	label.TextStrokeColor3 = Color3.fromHex("#070B14")
	return label
end

function Reveal.create(parent: Instance, payload: { [string]: any }, startHidden: boolean?)
	local root = Screen.frame(parent, {
		Name = "Reveal",
		Size = UDim2.fromScale(1, 1),
		Visible = not startHidden,
	})

	-- Subtle full-screen dim over the world so floating text reads crisply with zero modal box.
	local shade = Screen.backdrop(root, Color3.fromHex("#080D18"), if startHidden then 1 else 0.65)

	local picked = payload.rank and payload.board and payload.board[payload.rank]
	local tierName: string? = payload.tier
	local isTrue = tierName == TRUE_NAME
	local gainedPts = payload.gained or 0
	local tierColor = Color3.fromHex(Scoring.colorHex(tierName))
	local titleText = if isTrue
		then `TRUE NOILLIRK +{Screen.format(gainedPts)}`
		elseif tierName then string.upper(tierName)
		elseif payload.outcome == "passed" then "PASSED"
		elseif payload.outcome == "timeout" then "TIME'S UP"
		else "NOT LISTED"

	-- Center floating reveal stack (no opaque card or border).
	local centerGroup = Screen.frame(root, {
		Name = "FloatingReveal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.new(1, -40, 0, 290),
		ZIndex = 2,
	})
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(540, 320), Parent = centerGroup })
	local fitStack: UIScale = Ui.make("UIScale", { Parent = centerGroup })
	local stack = Screen.stack(centerGroup, 0, 8)
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- 1. Rarity icon (True Noillirk uses a larger prismatic crown).
	local iconWrap = Screen.frame(
		centerGroup,
		{ Size = UDim2.fromOffset(if isTrue then 56 else 36, if isTrue then 46 else 32), LayoutOrder = 1 }
	)
	local iconPattern = TIER_ICONS[tierName or "Miss"] or TIER_ICONS.Miss
	local icon =
		Toolbar.pixel(iconWrap, iconPattern, tierColor, UDim2.fromScale(0.5, 0.5), if isTrue then 6 else 4)
	if isTrue then
		for _, pixel in icon:GetChildren() do
			if pixel:IsA("Frame") then
				local band = math.clamp(pixel.Position.X.Offset / 42, 0, 0.999)
				pixel.BackgroundColor3 = PRISM[math.floor(band * #PRISM) + 1]
			end
		end
	end

	-- 2. Bold rarity-colored tier title.
	local titleSlot = Screen.frame(centerGroup, {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 40),
	})
	local title = makeFloatingText(titleSlot, titleText, {
		Name = "TierTitle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Title,
		TextColor3 = if tierName then tierColor else Theme.InkOnDark,
		MaxTextSize = 38,
	})
	local titleScale: UIScale? = nil
	if isTrue then
		titleScale = Ui.make("UIScale", { Parent = title })
		title.TextColor3 = Color3.new(1, 1, 1)
		Ui.make("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, PRISM[1]),
				ColorSequenceKeypoint.new(0.35, PRISM[2]),
				ColorSequenceKeypoint.new(0.65, PRISM[3]),
				ColorSequenceKeypoint.new(1, PRISM[4]),
			}),
			Parent = title,
		})
	end

	-- 3. Thin RARE ━━●━━ COMMON spectrum bar with a marker at this answer's tier.
	local spectrumRow = Screen.frame(centerGroup, {
		Name = "RaritySpectrum",
		Size = UDim2.fromOffset(250, 18),
		LayoutOrder = 3,
	})
	makeFloatingText(spectrumRow, "RARE", {
		Size = UDim2.fromOffset(44, 18),
		Font = Theme.Mono,
		TextColor3 = Color3.fromHex("#94A3B8"),
		MaxTextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local line = Screen.frame(spectrumRow, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(140, 2),
		BackgroundTransparency = 0.3,
		BackgroundColor3 = Color3.fromHex("#94A3B8"),
	})
	local spot = table.find(SPECTRUM_ORDER, tierName or "")
	if spot then
		local slot = if payload.settings and payload.settings.scoring == "Rare"
			then #SPECTRUM_ORDER - spot
			else spot - 1
		local marker = Screen.frame(line, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(slot / (#SPECTRUM_ORDER - 1), 0.5),
			Size = UDim2.fromOffset(10, 10),
			BackgroundTransparency = 0,
			BackgroundColor3 = tierColor,
		})
		Ui.corner(5).Parent = marker
		Ui.stroke(Color3.new(1, 1, 1), 1.5).Parent = marker
	end
	makeFloatingText(spectrumRow, "COMMON", {
		Position = UDim2.new(1, -50, 0, 0),
		Size = UDim2.fromOffset(50, 18),
		Font = Theme.Mono,
		TextColor3 = Color3.fromHex("#94A3B8"),
		MaxTextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	-- 4. Quoted canonical answer (or prompt/outcome note).
	local answerDisplay = if picked
		then `"{picked.text}"`
		elseif payload.offBoard and payload.canonical then `"{payload.canonical}" · off the board`
		elseif payload.perkNote then payload.perkNote
		elseif payload.saved then "Re-Inflate saved your climb!"
		elseif payload.usedReserve then "Reserve balloon saved your climb!"
		elseif payload.fell then "Out of balloons — back to Fernhollow"
		else (payload.text or "")
	local answerPill = makeFloatingText(centerGroup, answerDisplay, {
		Name = "CanonicalAnswer",
		LayoutOrder = 4,
		Font = Theme.BodyBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 32),
		MaxTextSize = 24,
	})

	Ui.corner(14).Parent = answerPill
	answerPill.BackgroundColor3 = Theme.LobbyNavy
	if picked and payload.kind == "Party" and picked.names and #picked.names > 0 then
		makeFloatingText(centerGroup, `{#picked.names} of {payload.participants} climbers matched`, {
			LayoutOrder = 5,
			Font = Theme.Mono,
			TextColor3 = Theme.Mint,
			Size = UDim2.new(1, 0, 0, 18),
			MaxTextSize = 13,
		})
	end

	-- 5. Rarity-colored +points, altitude gain, and +Feathers readout.
	local readoutRow = Screen.frame(centerGroup, {
		Name = "StatsReadout",
		Size = UDim2.fromOffset(420, 24),
		LayoutOrder = 6,
	})
	local readoutList = Ui.list(Enum.FillDirection.Horizontal, 8) :: UIListLayout
	readoutList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	readoutList.VerticalAlignment = Enum.VerticalAlignment.Center
	readoutList.Parent = readoutRow

	local feathersGained = if payload.feathersGained ~= nil
		then payload.feathersGained
		else (payload.lift or 0)
	if not isTrue then
		makeFloatingText(readoutRow, `+{Screen.format(gainedPts)} PTS`, {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 22),
			Font = Theme.Mono,
			TextColor3 = if tierName then tierColor else Theme.MutedOnDark,
			MaxTextSize = 16,
			LayoutOrder = 1,
		})
	end

	local altPrefix = if isTrue then "" else "•  "
	local altLabel = makeFloatingText(readoutRow, `{altPrefix}+{Screen.format(payload.lift or 0)}m`, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		Font = Theme.Mono,
		TextColor3 = Theme.InkOnDark,
		MaxTextSize = 16,
	})
	altLabel.LayoutOrder = 2

	local featherWrap = Screen.frame(readoutRow, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		LayoutOrder = 3,
	})
	local featherList = Ui.list(Enum.FillDirection.Horizontal, 4) :: UIListLayout
	featherList.VerticalAlignment = Enum.VerticalAlignment.Center
	featherList.Parent = featherWrap
	makeFloatingText(featherWrap, `•  +{Screen.format(feathersGained)}`, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		Font = Theme.Mono,
		TextColor3 = Theme.Gold,
		MaxTextSize = 16,
	})
	local featherIcon = Screen.frame(featherWrap, { Size = UDim2.fromOffset(18, 18) })
	Toolbar.pixel(
		featherIcon,
		{ ".....##", "....###", "...###.", "..###..", ".###...", ".#.....", "#......" },
		Theme.Gold,
		UDim2.fromScale(0.5, 0.5),
		2
	)

	if payload.restored then
		local restoredLabel = makeFloatingText(readoutRow, "•  +1 balloon", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 22),
			Font = Theme.Mono,
			TextColor3 = Theme.Mint,
			MaxTextSize = 15,
		})
		restoredLabel.LayoutOrder = 4
	end

	-- Multiplayer-only drawer listing every climber's answer this round (no full answer board).
	local boardOpen = payload.players ~= nil and #payload.players > 1
	local boardDrawer = Screen.panel(root, {
		Name = "BoardDrawer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -112),
		Size = UDim2.fromOffset(390, 200),
		BackgroundColor3 = Theme.LobbyNavy,
		Visible = boardOpen,
		ZIndex = 4,
	}, Theme.PromptEdge)
	boardDrawer.BackgroundTransparency = 0.16
	local drawerScroll = Screen.scroll(boardDrawer, UDim2.new(1, -12, 1, -12), UDim2.fromOffset(6, 6))
	Screen.stack(drawerScroll, 4, 4)

	if payload.players then
		Screen.label(drawerScroll, "THIS ROUND", {
			Font = Theme.Title,
			TextColor3 = Theme.Gold,
			MaxTextSize = 14,
			Size = UDim2.new(1, 0, 0, 20),
		})
		for _, entry in payload.players :: { any } do
			local row = Screen.panel(
				drawerScroll,
				{ Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = Theme.SlateRaised },
				Theme.PanelDeep
			)
			local badge =
				Screen.frame(row, { Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(1, 1) })
			Ui.make("UIScale", { Scale = 0.32, Parent = badge })
			local _, animate = buildMascot(badge, entry.mascot or "Capybara")
			animate(0, "idle")
			local playerName = Screen.label(row, entry.name, {
				Position = UDim2.fromOffset(30, 0),
				Size = UDim2.new(0.32, -30, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				MaxTextSize = 13,
			})
			local answer = Screen.label(row, entry.answer, {
				Position = UDim2.fromScale(0.32, 0),
				Size = UDim2.fromScale(0.36, 1),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				MaxTextSize = 13,
			})
			local tier = Screen.label(row, entry.tier or "-", {
				Position = UDim2.fromScale(0.68, 0),
				Size = UDim2.fromScale(0.18, 1),
				Font = Theme.Mono,
				TextColor3 = if entry.tier
					then Color3.fromHex(Scoring.colorHex(entry.tier))
					else Theme.MutedOnDark,
				MaxTextSize = 11,
			})
			local points = Screen.label(row, `+{entry.points}`, {
				Position = UDim2.fromScale(0.86, 0),
				Size = UDim2.fromScale(0.13, 1),
				Font = Theme.Mono,
				MaxTextSize = 12,
			})
			Screen.singleLine(points)
			local function layoutEntry()
				local stacked = row.AbsoluteSize.X < 390
				row.Size = UDim2.new(1, -6, 0, if stacked then 54 else 28)
				playerName.Size = if stacked then UDim2.new(0.72, -30, 0, 27) else UDim2.new(0.32, -30, 1, 0)
				points.Position = if stacked then UDim2.fromScale(0.72, 0) else UDim2.fromScale(0.86, 0)
				points.Size = if stacked then UDim2.new(0.27, 0, 0, 27) else UDim2.fromScale(0.13, 1)
				answer.Position = if stacked then UDim2.fromOffset(8, 27) else UDim2.fromScale(0.32, 0)
				answer.Size = if stacked then UDim2.new(0.64, -8, 0, 24) else UDim2.fromScale(0.36, 1)
				tier.Position = if stacked then UDim2.new(0.64, 0, 0, 27) else UDim2.fromScale(0.68, 0)
				tier.Size = if stacked then UDim2.new(0.36, -4, 0, 24) else UDim2.fromScale(0.18, 1)
			end
			drawerScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutEntry)
			layoutEntry()
		end
	end

	-- Bottom controls: the single coral-pink NEXT button (no answers/ranks button).
	local footer = Screen.frame(root, {
		Name = "Footer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.new(1, -32, 0, 96),
		ZIndex = 3,
	})
	local nextButton: TextButton? = nil
	local finishButton: TextButton? = nil
	local countdown: TextLabel? = nil
	if payload.kind == "Solo" and not payload.finished then
		local endless = payload.total == 0
		local advance = Screen.button(footer, "NEXT  >", function()
			if workspace:GetServerTimeNow() >= payload.endsAt - 0.15 then
				Remotes.Next:FireServer(payload.promptId)
			end
		end, {
			Name = "NextButton",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, if endless then -76 else 0, 1, 0),
			Size = UDim2.fromOffset(if endless then 142 else 188, 46),
			Font = Theme.Title,
			Visible = false,
		})
		nextButton = advance
		Screen.buttonColors(advance, Theme.LobbyCoral, Color3.new(1, 1, 1))
		if endless then
			local finish = Screen.button(footer, "FINISH", function()
				Remotes.Finish:FireServer(payload.promptId)
			end, {
				Name = "FinishButton",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 76, 1, 0),
				Size = UDim2.fromOffset(132, 46),
				Font = Theme.Title,
				BackgroundColor3 = Theme.LobbyNavy,
				Visible = false,
			})
			finishButton = finish
		end
	else
		countdown = makeFloatingText(footer, "", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.fromOffset(260, 36),
			Font = Theme.Mono,
			TextColor3 = Theme.InkOnDark,
			MaxTextSize = 15,
		})
	end

	return {
		root = root,
		rewardTitle = function(scale: number, opacity: number)
			if titleScale then
				titleScale.Scale = scale
				title.TextTransparency = 1 - opacity
				title.TextStrokeTransparency = 1 - 0.86 * opacity
				icon.Visible = opacity > 0
			end
		end,
		reveal = function()
			if root.Visible then
				return
			end
			root.Visible = true
			if Screen.reduceMotion then
				shade.BackgroundTransparency = 0.65
			else
				shade.BackgroundTransparency = 1
				TweenService:Create(
					shade,
					TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ BackgroundTransparency = 0.65 }
				):Play()
			end
		end,
		update = function()
			if not root.Visible then
				return
			end
			local remaining = math.max(0, payload.endsAt - workspace:GetServerTimeNow())
			if nextButton then
				nextButton.Visible = remaining <= 0.15
				if finishButton then
					finishButton.Visible = nextButton.Visible
				end
			elseif countdown then
				local label = if payload.finished then "Results" else "Next prompt"
				countdown.Text = `{label} in {math.max(1, math.ceil(remaining))}s`
			end
		end,
		layout = function(width: number, height: number, top: number, bottom: number, contentTop: number)
			local narrow = width < 640
			answerPill.BackgroundTransparency = if height < 490 then 0.12 else 1
			answerPill.Size =
				UDim2.new(1, if height < 490 then -24 else 0, 0, if height < 490 then 38 else 32)
			local footerInset = math.max(14, bottom)
			local drawerW = math.clamp(width - 40, 1, 420)
			local drawerH = math.clamp(height - top - bottom - 180, 130, 220)
			local drawerBottom = height - math.max(18, bottom) - 98
			fitStack.Scale = 1
			centerGroup.Position = UDim2.new(0.5, if narrow then -16 else 0, 0.45, 0)
			if (height < 490 or contentTop > height * 0.45 - 145) and not boardOpen then
				local available = math.max(1, height - footerInset - 54 - contentTop)
				fitStack.Scale = math.min(1, available / (if isTrue then 218 else 204))
				centerGroup.Position = UDim2.fromOffset(width / 2, contentTop + 145 * fitStack.Scale)
			end
			local drawerX = width / 2
			if boardOpen and height < 490 and width >= 580 then
				-- Beside the result, the answer list has room for full-height rows.
				drawerW = math.floor(width * 0.4)
				drawerW = math.min(drawerW, width - 430)
				drawerX = width - drawerW / 2 - 112
				drawerBottom = height - footerInset - 42
				drawerH = math.max(1, drawerBottom - contentTop)
				fitStack.Scale =
					math.min(1, drawerH / (if isTrue then 218 else 204), (width - drawerW - 120) / 540)
				centerGroup.Position =
					UDim2.fromOffset((width - drawerW - 100) / 2, contentTop + 145 * fitStack.Scale)
			elseif boardOpen then
				-- Leave separate bands for the reveal content, scrollable board and countdown.
				local first = contentTop + 6
				drawerBottom = height - footerInset - 48
				local available = math.max(2, drawerBottom - first)
				drawerH = math.min(drawerH, math.floor(available * 0.40))
				local stackSpace = math.max(1, available - drawerH - 6)
				local contentHeight = if isTrue then 218 else 204
				fitStack.Scale = math.min(1, stackSpace / contentHeight)
				centerGroup.Position = UDim2.fromOffset(width / 2, first + 145 * fitStack.Scale)
			end
			boardDrawer.Size = UDim2.fromOffset(drawerW, drawerH)
			boardDrawer.Position = UDim2.fromOffset(drawerX, drawerBottom)
			footer.Position = UDim2.new(0.5, 0, 1, -footerInset)
		end,
	}
end

return Reveal
