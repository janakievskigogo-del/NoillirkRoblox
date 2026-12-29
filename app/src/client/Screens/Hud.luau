--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Scoring = require(Shared.Scoring)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Toolbar = require(script.Parent.Toolbar)

local Hud = {}
local MAX_SQUARES = 20
local balloonColors = { Color3.fromHex("#83BDEA"), Theme.Gold, Color3.fromHex("#EE9FB7") }

local function readout(parent: Instance, caption: string, color: Color3, icon: string?, side: number)
	local panel = Screen.panel(
		parent,
		{ Name = caption, BackgroundColor3 = Theme.Slate, SkinOptions = { deco = side } },
		Theme.PromptEdge
	)
	local name = Screen.label(panel, caption, {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 16),
		MaxTextSize = 12,
		TextColor3 = Theme.InkOnDark,
	})
	local digits = Screen.label(panel, "", {
		Position = UDim2.fromOffset(2, 17),
		Size = UDim2.new(1, -4, 0, 25),
		Font = if Screen.skin then Theme.Title else Theme.Mono,
		MaxTextSize = 20,
		TextColor3 = color,
	})
	Screen.singleLine(digits)
	if Screen.skin then
		local glyphs: { Frame } = {}
		for scale = 2, 3 do
			if icon then
				local glyph = Toolbar.icon(
					panel,
					icon,
					UDim2.new(0, 13 + 7 * scale, 0.5, 1),
					scale,
					if icon == "peak" then Color3.new(1, 1, 1) else color
				)
				glyphs[scale] = glyph
				if icon == "peak" then
					Screen.skin.follow(glyph, function()
						for _, pixel in glyph:GetChildren() do
							if pixel.Name == "Second" then
								(pixel :: Frame).BackgroundColor3 = Screen.skin.accent()
							end
						end
					end)
				end
			end
		end
		-- The caption over the number inside the carved rim, with the icon on the left where there is room.
		local function fit()
			local size = panel.AbsoluteSize
			local cell = if size.Y < 50 then 2 else Screen.cell()
			local rim = 3 * cell
			local roomy = icon ~= nil and size.X >= (if cell == 3 then 140 else 108)
			for scale, glyph in glyphs do
				glyph.Visible = roomy and scale == cell
			end
			local left = if roomy then 16 + 14 * cell else rim + 3
			local inner = size.Y - 2 * rim
			local top = math.max(12, math.floor(inner * 0.42))
			name.Position = UDim2.fromOffset(left, rim)
			name.Size = UDim2.new(1, -left - rim - 3, 0, top)
			digits.Position = UDim2.fromOffset(left, rim + top)
			digits.Size = UDim2.new(1, -left - rim - 3, 0, inner - top)
		end
		panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	end
	return panel, digits
end

function Hud.create(parent: Instance, pause: () -> (), toggleSound: () -> (), duelTopic: string?)
	local root = Screen.frame(parent, { Name = "ClimbHud", Size = UDim2.fromScale(1, 1) })
	local pauseButton = Toolbar.control(root, "Pause", pause)
	local altitude, altitudeText = readout(root, "ALTITUDE", Theme.Gold, "peak", 1)
	local score, scoreText = readout(
		root,
		if duelTopic then "RANKED 1V1" else "SCORE",
		if duelTopic then Theme.Gold else Theme.Mint,
		if duelTopic then nil else "star",
		2
	)
	if duelTopic then
		scoreText.Text = duelTopic
		scoreText.Font = Theme.BodyBold
		scoreText.UITextSizeConstraint.MaxTextSize = 14
	end
	local sound, setSound = Toolbar.sound(root, toggleSound)
	local progress = Screen.panel(
		root,
		{ Name = "Progress", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Theme.Slate },
		Theme.PromptEdge
	)

	-- Row of prompt squares filled with each finished prompt's exact tier rarity color.
	local squaresRow = Screen.frame(progress, {
		Name = "PromptSquares",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.new(1, -16, 0, 14),
	})
	local squares: { { frame: Frame, stroke: UIStroke, prism: UIGradient } } = {}
	for i = 1, MAX_SQUARES do
		local sq = Screen.frame(squaresRow, {
			Name = "Sq" .. tostring(i),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromHex("#252C3D"),
			Visible = false,
		})
		Ui.corner(2).Parent = sq
		local stroke = Ui.stroke(Color3.fromHex("#434D66"), 1) :: UIStroke
		stroke.Parent = sq
		-- Shimmering prismatic gold, switched on only for a True Noillirk prompt.
		local prism = Ui.make("UIGradient", {
			Enabled = false,
			Rotation = 35,
			Offset = Vector2.new(-0.5, 0),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFD86B")),
				ColorSequenceKeypoint.new(0.4, Color3.fromHex("#FFF6D0")),
				ColorSequenceKeypoint.new(0.6, Color3.fromHex("#FF9BE3")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#9FEFFF")),
			}),
			Parent = sq,
		}) :: UIGradient
		game:GetService("TweenService")
			:Create(
				prism,
				TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Offset = Vector2.new(0.5, 0) }
			)
			:Play()
		squares[i] = { frame = sq, stroke = stroke, prism = prism }
	end

	local roundText = Screen.label(progress, "", {
		Position = UDim2.fromOffset(4, 22),
		Size = UDim2.new(1, -8, 0, 18),
		Font = Theme.Mono,
		TextColor3 = Color3.fromHex("#CBD5E1"),
		MaxTextSize = 12,
	})
	local lives = Screen.row(progress, 20)
	lives.Position = UDim2.fromOffset(0, 3)
	local lifeIcons = {}
	for i, color in balloonColors do
		lifeIcons[i] = Toolbar.pixel(
			lives,
			{ "..###..", ".#####.", "#######", "#######", ".#####.", "..###..", "...#...", "....#.." },
			color,
			UDim2.new(0.5, (i - 2) * 24, 0.5, 0),
			2
		)
	end

	-- The prompt counter hangs from the top of the screen.
	local ropes = Screen.hang(progress, 30)
	local lastMeters = -1
	local currentTotal = 7
	local lastWidth, lastLeft, lastTop, lastRight = 0, 0, 0, 0

	local function squareMetrics(total: number): (number, number)
		if total <= 10 then
			return 11, 4
		elseif total <= 15 then
			return 9, 3
		end
		return 7, 2
	end

	local function applyProgressWidth(): number
		local least = if Screen.cell() == 3 then 204 else 154
		if currentTotal <= 0 then
			return least
		end
		local sqSize, sqGap = squareMetrics(math.min(currentTotal, MAX_SQUARES))
		local count = math.min(currentTotal, MAX_SQUARES)
		local rowW = count * sqSize + math.max(0, count - 1) * sqGap
		return math.max(least, rowW + (if Screen.cell() == 3 then 40 else 24))
	end

	-- Tablets fit the slim 42 px readouts beside Roblox's buttons: a finer frame leaves their words room.
	local fine = false
	local function refine(on: boolean)
		if on ~= fine and Screen.skin then
			fine = on
			local cell = if on then 2 else nil
			Screen.dress(altitude, "plate", { deco = 1, cell = cell })
			Screen.dress(score, "plate", { deco = 2, cell = cell })
			Screen.dress(progress, "plate", { deco = 0, cell = cell })
		end
	end

	local function layoutProgress(width: number, left: number, top: number, right: number): number
		lastWidth, lastLeft, lastTop, lastRight = width, left, top, right
		if width <= 0 then
			return top + 44
		end
		local usable = width - left - right
		local progW = applyProgressWidth()
		local m = Screen.measure(root:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui)
		local mobile = m.height < 480 or game:GetService("UserInputService").TouchEnabled
		local slim = not duelTopic and mobile and m.free >= progW + 160
		Screen.slim(pauseButton, slim, 4)
		Screen.slim(sound, slim, 4)
		for _, rope in ropes do
			rope.Visible = not slim
		end
		local roomy = Screen.cell() == 3 and not slim
		refine(slim and Screen.cell() == 3)
		if Screen.skin then
			squaresRow.Position = UDim2.new(0.5, 0, 0, if roomy then 11 else 7)
			lives.Position = UDim2.fromOffset(0, if roomy then 9 else 5)
			roundText.Position = UDim2.fromOffset(10, if roomy then 28 else 23)
			roundText.Size = UDim2.new(1, -20, 0, if roomy then 17 else 15)
		end
		if roomy then
			-- Framed controls: 54 px boxes in 60 px frames.
			local unit, gap = 54, 12
			local side = (usable - progW) / 2 - unit - 2 * gap
			local twoRows = side < 96
			local wide =
				math.floor(math.clamp(if twoRows then usable / 2 - unit - 2 * gap else side, 68, 174))
			pauseButton.Size, sound.Size = UDim2.fromOffset(unit, unit), UDim2.fromOffset(unit, unit)
			pauseButton.Position = UDim2.fromOffset(left, top)
			altitude.Position = UDim2.fromOffset(left + unit + gap, top)
			altitude.Size = UDim2.fromOffset(wide, unit)
			sound.Position = UDim2.new(1, -right - unit, 0, top)
			score.Position = UDim2.new(1, -right - unit - gap - wide, 0, top)
			score.Size = altitude.Size
			progress.Position =
				UDim2.new(0.5, (left - right) / 2, 0, if twoRows then top + unit + gap else top)
			progress.Size = UDim2.fromOffset(progW, unit)
			for _, rope in ropes do
				rope.Visible = not twoRows
			end
			if duelTopic then
				progress.Visible = false
				return top + unit
			end
			return top + (if twoRows then 2 * unit + gap else unit)
		end
		pauseButton.Size, sound.Size = UDim2.fromOffset(44, 44), UDim2.fromOffset(44, 44)
		if slim then
			local y = m.barY - m.top
			local w = math.clamp(math.round(width * 0.13), 78, 102)
			local scoreX = m.barEnd - 50 - w
			pauseButton.Position = UDim2.fromOffset(left, 0)
			altitude.Position, altitude.Size = UDim2.fromOffset(left + 49, 1), UDim2.fromOffset(w, 42)
			sound.Position = UDim2.fromOffset(m.barEnd - 44, y)
			score.Position, score.Size = UDim2.fromOffset(scoreX, y + 1), UDim2.fromOffset(w, 42)
			progress.Position = UDim2.fromOffset(
				math.clamp(
					width / 2,
					m.barStart + progW / 2,
					math.max(m.barStart + progW / 2, scoreX - progW / 2 - 6)
				),
				y
			)
			progress.Size = UDim2.fromOffset(progW, 44)
			return 0
		end
		local twoRows = usable < progW + 360
		for _, rope in ropes do
			rope.Visible = not twoRows
		end
		local readoutWidth = math.clamp((usable - 116) / 2, 68, 116)
		pauseButton.Position = UDim2.fromOffset(left, top)
		altitude.Position, altitude.Size =
			UDim2.fromOffset(left + 52, top), UDim2.fromOffset(readoutWidth, 44)
		sound.Position = UDim2.new(1, -right - 44, 0, top)
		score.Position, score.Size =
			UDim2.new(1, -right - 52 - readoutWidth, 0, top), UDim2.fromOffset(readoutWidth, 44)
		progress.Position = UDim2.new(0.5, (left - right) / 2, 0, if twoRows then top + 52 else top)
		progress.Size = UDim2.fromOffset(progW, 44)
		if duelTopic then
			progress.Visible = false
			return top + 44
		end
		return top + (if twoRows then 96 else 44)
	end

	return {
		root = root,
		sound = setSound,
		-- Leave the center slot for the question when the keyboard takes half the screen.
		typing = function(tight: boolean, width: number, height: number?)
			progress.Visible = not tight and not duelTopic
			altitude.Visible = (not tight or width >= 640) and (not duelTopic or width >= 580)
			score.Visible = altitude.Visible
			if duelTopic and width < 580 and not tight and (height or 0) > 470 then
				local w = math.min(115, (width - 166) / 2)
				altitude.Visible, score.Visible = true, true
				altitude.Position, score.Position = UDim2.fromOffset(5, 55), UDim2.new(1, -w - 5, 0, 55)
				altitude.Size, score.Size = UDim2.fromOffset(w, 38), UDim2.fromOffset(w, 38)
			end
		end,
		altitude = function(value: number)
			local meters = math.round(value)
			if meters ~= lastMeters then
				lastMeters = meters
				altitudeText.Text = Screen.format(meters) .. " m"
			end
		end,
		stats = function(points: number)
			if not duelTopic then
				scoreText.Text = Screen.format(points)
			end
		end,
		progress = function(
			round: number,
			total: number,
			count: number,
			_lastTier: string?,
			history: { string }?
		)
			currentTotal = total
			local endless = total == 0
			squaresRow.Visible = not endless
			lives.Visible = endless
			roundText.Text = if endless then `PROMPT {round}` else `PROMPT {round} OF {total}`
			if not endless then
				local shown = math.min(total, MAX_SQUARES)
				local sqSize, sqGap = squareMetrics(shown)
				local rowW = shown * sqSize + math.max(0, shown - 1) * sqGap
				squaresRow.Size = UDim2.fromOffset(rowW, 14)
				local completed = history or {}
				for i, sq in squares do
					sq.frame.Visible = i <= shown
					if sq.frame.Visible then
						sq.frame.Size = UDim2.fromOffset(sqSize, sqSize)
						sq.frame.Position = UDim2.new(0, (i - 1) * (sqSize + sqGap), 0.5, 0)
						local tierName = completed[i]
						sq.prism.Enabled = tierName == "True Noillirk" and not Screen.reduceMotion
						if tierName == "True Noillirk" then
							sq.frame.BackgroundColor3 = Color3.new(1, 1, 1)
							sq.stroke.Color = Color3.fromHex("#FFE680")
						elseif tierName then
							local color = Color3.fromHex(Scoring.colorHex(tierName))
							sq.frame.BackgroundColor3 = color
							sq.stroke.Color = color:Lerp(Color3.new(1, 1, 1), 0.35)
						elseif i == round then
							sq.frame.BackgroundColor3 = Color3.new(1, 1, 1)
							sq.stroke.Color = Color3.new(1, 1, 1)
						else
							sq.frame.BackgroundColor3 = Color3.fromHex("#252C3D")
							sq.stroke.Color = Color3.fromHex("#434D66")
						end
					end
				end
			else
				for _, sq in squares do
					sq.frame.Visible = false
				end
				for i, icon in lifeIcons do
					icon.Visible = i <= count
				end
			end
			if lastWidth > 0 then
				layoutProgress(lastWidth, lastLeft, lastTop, lastRight)
			end
		end,
		layout = layoutProgress,
	}
end

return Hud
