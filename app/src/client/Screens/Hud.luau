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

local function readout(parent: Instance, caption: string, color: Color3)
	local panel = Screen.panel(parent, { BackgroundColor3 = Theme.Slate }, Theme.PromptEdge)
	Screen.label(panel, caption, {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 16),
		MaxTextSize = 12,
		TextColor3 = Theme.InkOnDark,
	})
	local digits = Screen.label(panel, "", {
		Position = UDim2.fromOffset(2, 17),
		Size = UDim2.new(1, -4, 0, 25),
		Font = Theme.Mono,
		MaxTextSize = 20,
		TextColor3 = color,
	})
	Screen.singleLine(digits)
	return panel, digits
end

function Hud.create(parent: Instance, pause: () -> (), toggleSound: () -> ())
	local root = Screen.frame(parent, { Name = "ClimbHud", Size = UDim2.fromScale(1, 1) })
	local pauseButton = Toolbar.control(root, "Pause", pause)
	local altitude, altitudeText = readout(root, "ALTITUDE", Theme.Gold)
	local score, scoreText = readout(root, "SCORE", Theme.Mint)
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
		if currentTotal <= 0 then
			return 154
		end
		local sqSize, sqGap = squareMetrics(math.min(currentTotal, MAX_SQUARES))
		local count = math.min(currentTotal, MAX_SQUARES)
		local rowW = count * sqSize + math.max(0, count - 1) * sqGap
		return math.max(154, rowW + 24)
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
		local slim = mobile and m.free >= progW + 212
		Screen.slim(pauseButton, slim, 4)
		Screen.slim(sound, slim, 4)
		if slim then
			local y = m.barY - m.top
			local w = math.clamp(math.round(width * 0.13), 78, 102)
			local scoreX = m.gearX - 54 - w
			pauseButton.Position = UDim2.fromOffset(left, 0)
			altitude.Position, altitude.Size = UDim2.fromOffset(left + 49, 1), UDim2.fromOffset(w, 42)
			sound.Position = UDim2.fromOffset(m.gearX - 48, y)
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
		local readoutWidth = math.clamp((usable - 116) / 2, 68, 116)
		pauseButton.Position = UDim2.fromOffset(left, top)
		altitude.Position, altitude.Size =
			UDim2.fromOffset(left + 52, top), UDim2.fromOffset(readoutWidth, 44)
		sound.Position = UDim2.new(1, -right - 44, 0, top)
		score.Position, score.Size =
			UDim2.new(1, -right - 52 - readoutWidth, 0, top), UDim2.fromOffset(readoutWidth, 44)
		progress.Position = UDim2.new(0.5, (left - right) / 2, 0, if twoRows then top + 52 else top)
		progress.Size = UDim2.fromOffset(progW, 44)
		return top + (if twoRows then 96 else 44)
	end

	return {
		root = root,
		sound = setSound,
		-- Leave the center slot for the question when the keyboard takes half the screen.
		typing = function(tight: boolean, width: number)
			progress.Visible = not tight
			altitude.Visible = not tight or width >= 640
			score.Visible = altitude.Visible
		end,
		altitude = function(value: number)
			local meters = math.round(value)
			if meters ~= lastMeters then
				lastMeters = meters
				altitudeText.Text = Screen.format(meters) .. " m"
			end
		end,
		stats = function(points: number)
			scoreText.Text = Screen.format(points)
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
