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
-- The result's rows are laid out this wide, then scaled to the board.
local CONTENT_WIDTH = 500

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
	-- With its own board the result only dims the world behind the pet (World.dim), so the pet stays bright.
	local tint = if Screen.skin then 1 else 0.65
	local shade = Screen.backdrop(root, Color3.fromHex("#080D18"), if startHidden then 1 else tint)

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

	-- The result's own board; the equipped pet stands on its top beam (layout returns where).
	local board = Screen.frame(root, { Name = "ResultBoard", AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2 })
	Screen.dress(board, "board", {})
	local centerGroup = Screen.frame(root, {
		Name = "FloatingReveal",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(CONTENT_WIDTH, 290),
		ZIndex = 3,
	})
	local fitStack: UIScale = Ui.make("UIScale", { Parent = centerGroup })
	local stack = Screen.stack(centerGroup, 0, 8)
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- 1. Rarity icon beside the tier name (True Noillirk uses a larger prismatic crown above it).
	local titleRow =
		Screen.frame(centerGroup, { Name = "TitleRow", Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 2 })
	if not isTrue then
		local list = Ui.list(Enum.FillDirection.Horizontal, 14) :: UIListLayout
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Parent = titleRow
	end
	local iconWrap = Screen.frame(
		if isTrue then centerGroup else titleRow,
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
	local title = makeFloatingText(titleRow, titleText, {
		Name = "TierTitle",
		LayoutOrder = 2,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = if isTrue then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		Size = if isTrue then UDim2.fromScale(1, 1) else UDim2.fromScale(0, 1),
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
		Size = UDim2.fromOffset(440, 22),
		LayoutOrder = 3,
	})
	makeFloatingText(spectrumRow, "RARE", {
		Size = UDim2.fromOffset(52, 22),
		TextColor3 = Color3.fromHex("#B8C0CE"),
		MaxTextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local line = Screen.frame(spectrumRow, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 9),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("#33405A"),
	})
	Ui.stroke(Color3.fromHex("#060A12"), 2).Parent = line
	local spot = table.find(SPECTRUM_ORDER, tierName or "")
	if spot then
		local slot = if payload.settings and payload.settings.scoring == "Rare"
			then #SPECTRUM_ORDER - spot
			else spot - 1
		local marker = Screen.frame(line, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(slot / (#SPECTRUM_ORDER - 1), 0.5),
			Size = UDim2.fromOffset(20, 20),
			BackgroundTransparency = 0,
			BackgroundColor3 = tierColor,
		})
		Ui.stroke(Color3.fromHex("#060A12"), 2).Parent = marker
		Screen.frame(marker, {
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(1, -6, 0, 5),
			BackgroundTransparency = 0,
			BackgroundColor3 = tierColor:Lerp(Color3.new(1, 1, 1), 0.7),
		})
	end
	makeFloatingText(spectrumRow, "COMMON", {
		Position = UDim2.new(1, -55, 0, 0),
		Size = UDim2.fromOffset(78, 22),
		TextColor3 = Color3.fromHex("#B8C0CE"),
		MaxTextSize = 14,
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
	makeFloatingText(centerGroup, answerDisplay, {
		Name = "CanonicalAnswer",
		LayoutOrder = 4,
		Font = Theme.BodyBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 32),
		MaxTextSize = 24,
	})

	if picked and payload.kind == "Party" and picked.names and #picked.names > 0 then
		makeFloatingText(centerGroup, `{#picked.names} of {payload.participants} climbers matched`, {
			LayoutOrder = 5,
			Font = Theme.Mono,
			TextColor3 = Theme.Mint,
			Size = UDim2.new(1, 0, 0, 18),
			MaxTextSize = 13,
		})
	end

	-- 5. Points, altitude gain and Feathers, each in its own sunken box.
	local readoutRow = Screen.frame(centerGroup, {
		Name = "StatsReadout",
		Size = UDim2.new(1, 0, 0, 38),
		LayoutOrder = 6,
	})
	local feathersGained = if payload.feathersGained ~= nil
		then payload.feathersGained
		else (payload.lift or 0)
	local stats: { { text: string, color: Color3, feather: boolean? } } = {}
	if not isTrue then
		table.insert(stats, {
			text = `+{Screen.format(gainedPts)} PTS`,
			color = if tierName then tierColor else Theme.MutedOnDark,
		})
	end
	table.insert(stats, { text = `+{Screen.format(payload.lift or 0)} m`, color = Theme.InkOnDark })
	table.insert(stats, { text = `+{Screen.format(feathersGained)}`, color = Theme.Gold, feather = true })
	if payload.restored then
		table.insert(stats, { text = "+1 balloon", color = Theme.Mint })
	end
	local boxWidth = math.min(138, (CONTENT_WIDTH - 10 * (#stats - 1)) // #stats)
	for i, stat in stats do
		local box = Screen.frame(readoutRow, {
			Name = "Stat",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, (i - (#stats + 1) / 2) * (boxWidth + 10), 0, 0),
			Size = UDim2.new(0, boxWidth, 1, 0),
			BackgroundColor3 = Theme.PanelDeep,
			BackgroundTransparency = 0,
		})
		Screen.dress(box, "well", { cell = 3 })
		Screen.label(box, stat.text, {
			Position = UDim2.fromOffset(if stat.feather then 34 else 10, 0),
			Size = UDim2.new(1, if stat.feather then -44 else -20, 1, 0),
			TextColor3 = stat.color,
			MaxTextSize = 18,
		})
		if stat.feather then
			Toolbar.icon(
				box,
				"feather",
				UDim2.new(0, 24, 0.5, 0),
				2,
				Color3.fromHex("#FFE9A0"),
				Theme.GoldEdge
			)
		end
	end
	-- What the rows add up to at full size: 8 px between them.
	local contentHeight = 40 + 22 + 32 + 38 + 3 * 8
	if isTrue then
		contentHeight += 46 + 8
	end
	if picked and payload.kind == "Party" and picked.names and #picked.names > 0 then
		contentHeight += 18 + 8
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
	local drawerScroll = Screen.scroll(boardDrawer, UDim2.new(1, -28, 1, -28), UDim2.fromOffset(14, 14))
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
				{ Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = Theme.SlateRaised, Skin = "well" },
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
	local timer: Frame? = nil
	if payload.kind == "Solo" and not payload.finished then
		local endless = payload.total == 0
		local advance = Screen.button(footer, "NEXT", function()
			if workspace:GetServerTimeNow() >= payload.endsAt - 0.15 then
				Remotes.Next:FireServer(payload.promptId)
			end
		end, {
			Name = "NextButton",
			Cue = "ui_primary_btn",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, if endless then -84 else 0, 1, 0),
			Size = UDim2.fromOffset(if endless then 158 else 252, 46),
			Font = Theme.Title,
			Visible = false,
		})
		nextButton = advance
		Screen.buttonColors(advance, Theme.LobbyCoral, Color3.new(1, 1, 1))
		Toolbar.mark(advance, "next")
		if Screen.skin then
			advance.Font = Theme.BodyBold
			local limits = advance:FindFirstChildOfClass("UITextSizeConstraint")
			if limits then
				limits.MaxTextSize = 24
			end
		end
		if endless then
			local finish = Screen.button(footer, "FINISH", function()
				Remotes.Finish:FireServer(payload.promptId)
			end, {
				Name = "FinishButton",
				Cue = "ui_primary_btn",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 84, 1, 0),
				Size = UDim2.fromOffset(150, 46),
				Font = Theme.Title,
				BackgroundColor3 = Theme.LobbyNavy,
				Visible = false,
			})
			finishButton = finish
			if Screen.skin then
				finish.Font = Theme.BodyBold
			end
			Toolbar.mark(finish, "flag")
		end
	else
		-- With the board, on a little sign at its foot.
		if Screen.skin then
			timer = Screen.panel(footer, {
				Name = "Timer",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromOffset(230, 40),
			})
		end
		countdown = makeFloatingText(timer or footer, "", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = if timer then UDim2.fromScale(0.5, 1) else UDim2.new(0.5, 0, 1, -4),
			Size = if timer then UDim2.new(1, -20, 1, 0) else UDim2.fromOffset(260, 36),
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
				shade.BackgroundTransparency = tint
			else
				shade.BackgroundTransparency = 1
				TweenService:Create(
					shade,
					TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ BackgroundTransparency = tint }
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
		-- Places the board, the buttons on its foot and the players' answers. Returns the line a pet stands on (the
		-- top beam), the height free above it and the board's centre, all in screen px of this layer.
		layout = function(
			width: number,
			height: number,
			_top: number,
			bottom: number,
			contentTop: number,
			limit: number?
		): (number, number, number)
			local cell = math.max(2, Screen.cell())
			local reach = 8 * cell
			local buttonH = if cell == 3 then 58 else 46
			local half = buttonH // 2
			for _, button in { nextButton, finishButton } :: { TextButton } do
				button.Size = UDim2.fromOffset(button.Size.X.Offset, buttonH)
			end
			local floor = height - math.max(if cell == 3 then 18 else 8, bottom)
			local centerX = width / 2
			local padTop, padBottom =
				if cell == 3 then 14 else 6, if nextButton or not boardOpen then half + 2 else 14
			local maxScale = math.min(1, (width - 2 * reach - 40) / (CONTENT_WIDTH + 20))
			if limit then
				-- The player list stands on the right: the board stays clear of it.
				maxScale = math.min(maxScale, 2 * (limit - centerX - reach) / (CONTENT_WIDTH + 20))
			end
			if timer then
				timer.Size = UDim2.fromOffset(if cell == 3 then 230 else 190, if cell == 3 then 42 else 32)
			end
			local petRoom = if cell == 3 then 120 else 62
			local boardFloor = floor - half - reach
			if boardOpen then
				local beside = height < 490 and width >= 580
				local drawerW = math.clamp(width - 40, 1, 420)
				local drawerH, drawerX, drawerBottom = 0, width / 2, floor - 40
				if beside then
					-- Beside the result, the answer list has room for full-height rows.
					drawerW = math.min(math.floor(width * 0.4), width - 430)
					drawerX = width - drawerW / 2 - 112
					drawerH = math.max(1, drawerBottom - contentTop - 4)
					centerX = (width - drawerW - 116) / 2
					maxScale = math.min(maxScale, (width - drawerW - 136 - 2 * reach) / (CONTENT_WIDTH + 20))
					boardFloor = floor - 40 - reach
				else
					drawerH = math.clamp((drawerBottom - contentTop) * 0.3, 90, 190)
					boardFloor = drawerBottom - drawerH - reach - 10
				end
				boardDrawer.Size = UDim2.fromOffset(drawerW, drawerH)
				boardDrawer.Position = UDim2.fromOffset(drawerX, drawerBottom)
			end
			local space = boardFloor - contentTop - petRoom - reach - padTop - padBottom
			local scale = math.clamp(math.min(maxScale, space / contentHeight), 0.3, 1)
			local boardW = math.max(math.floor((CONTENT_WIDTH + 20) * scale), 60 * cell - 2 * reach)
			local boardH = math.floor(contentHeight * scale) + padTop + padBottom
			-- As low as the buttons allow on short screens, around the middle on tall ones.
			local boardTop = math.floor(
				math.max(
					contentTop + reach,
					math.min(boardFloor - boardH, math.max(height * 0.5, contentTop + reach + petRoom))
				)
			)
			board.Position = UDim2.fromOffset(centerX, boardTop)
			board.Size = UDim2.fromOffset(boardW, boardH)
			fitStack.Scale = scale
			centerGroup.Position = UDim2.fromOffset(centerX, boardTop + padTop)
			if nextButton or not boardOpen then
				local foot = if nextButton then half else half - (if cell == 3 then 10 else 7)
				footer.Position = UDim2.fromOffset(centerX, boardTop + boardH + reach + foot)
			else
				footer.Position = UDim2.new(0.5, 0, 0, floor)
			end
			return boardTop - reach, boardTop - reach - contentTop, centerX
		end,
	}
end

return Reveal
