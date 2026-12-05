--!strict

local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Sounds = require(script.Parent.Parent.Sounds)
local PromptFrame = require(script.Parent.Parent.PromptFrame)
local Timer = require(script.Parent.Timer)

local DOCK_HEIGHT = 88
local HINT_HEIGHT = 45
local CONFIRM_ACTION = "NoillirkConfirm"
local Round = {}

function Round.sideBySide(width: number): boolean
	return width >= 770
end

function Round.fit(
	width: number,
	height: number,
	bottom: number,
	shelf: number
): (number, number, number, number)
	local sideBySide = Round.sideBySide(width)
	local cardHeight = if height < 460 then 67 elseif height < 620 then 88 else 108
	local answerTop = height - bottom - DOCK_HEIGHT
	local scale = math.clamp((answerTop - shelf - (if sideBySide then 0 else cardHeight) - 12) / 215, 0.22, 1)
	local cardOffset = if sideBySide then -cardHeight / 2 else 34 * scale + 12
	local center =
		math.min(math.max(shelf + 116 * scale, height * 0.45), answerTop - 10 - cardHeight - cardOffset)
	return center, scale, cardHeight, cardOffset
end

function Round.promptHorizontal(width: number, left: number, right: number, panelX: number?): (number, number)
	local available = width - left - right
	local outset = PromptFrame.outset
	local minLeft, maxRight = left + outset, width - right - outset
	local wide = Round.sideBySide(width)
	if panelX then
		minLeft = math.max(minLeft, width * 0.235)
		maxRight = panelX - outset - 6
	end
	local preferredWidth = if wide then math.min(available / 2 - 105, 440) else math.min(available - 60, 515)
	local cardWidth = math.clamp(preferredWidth, 1, math.max(1, maxRight - minLeft))
	local preferredLeft = if wide then width / 2 + 75 else left + available / 2 - 21 - cardWidth / 2
	local cardLeft = math.clamp(preferredLeft, minLeft, math.max(minLeft, maxRight - cardWidth))
	return cardLeft + cardWidth / 2 - width / 2, cardWidth
end

function Round.promptVertical(
	shelf: number,
	dockTop: number,
	preferredHeight: number,
	hasHint: boolean
): (number, number, number, boolean)
	local top = math.ceil(shelf + PromptFrame.outset)
	local bottom = math.floor(dockTop - (if hasHint then HINT_HEIGHT + 5 else 0) - PromptFrame.outset - 4)
	if bottom - top >= preferredHeight then
		return top, bottom - preferredHeight, preferredHeight, false
	end
	-- Use the dock's message row for hints and keep the controls inside the compact card.
	top = math.ceil(shelf + 2)
	bottom = math.floor(dockTop - 4)
	local cardHeight = math.clamp(bottom - top, 0, preferredHeight)
	return top, math.max(top, bottom - cardHeight), cardHeight, true
end

function Round.create(
	parent: Instance,
	payload: { [string]: any },
	openBoosts: () -> (),
	canFocus: () -> boolean
)
	local root = Screen.frame(parent, { Name = "Round", Size = UDim2.fromScale(1, 1) })
	local prompt = Screen.panel(
		root,
		{ Name = "Prompt", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Theme.PromptFill },
		Theme.PromptEdge
	)
	local tint =
		Screen.frame(prompt, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.87, Visible = false })
	Ui.corner(6).Parent = tint
	Ui.make("UIGradient", { Transparency = NumberSequence.new(1, 0), Parent = tint })
	local scoring = if payload.settings and payload.settings.scoring == "Rare"
		then "RARE: rarer = higher"
		else "CROWD: popular = higher"
	local promptNumber = if payload.total == 0
		then `PROMPT {payload.round} · {scoring}`
		else `PROMPT {payload.round} OF {payload.total} · {scoring}`
	local caption = Screen.label(prompt, promptNumber, {
		Position = UDim2.fromOffset(12, 7),
		Size = UDim2.new(1, -99, 0, 19),
		Font = Theme.Mono,
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
	})
	local question = Screen.label(prompt, payload.text, {
		Position = UDim2.fromOffset(12, 29),
		Size = UDim2.new(1, -24, 1, -35),
		MaxTextSize = 28,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local boosts = Screen.button(prompt, "Boosts", openBoosts, {
		Name = "Boosts",
		Size = UDim2.fromOffset(72, 44),
		Position = UDim2.new(1, -78, 0, -21),
		ZIndex = 3,
	})
	local boostMinimum = assert(boosts:FindFirstChildOfClass("UISizeConstraint"))

	local footer = Screen.panel(root, {
		Name = "Answers",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Theme.Slate,
	}, Theme.GoldEdge)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(710, DOCK_HEIGHT), Parent = footer })
	local timer, updateTimer =
		Timer.create(footer, payload.answerDuration or (payload.settings or {}).seconds)
	timer.Position = UDim2.fromOffset(5, 54)
	local bounceLine = Screen.label(footer, "", {
		Name = "BounceMessage",
		Visible = false,
		Position = UDim2.fromOffset(62, 4),
		Size = UDim2.new(1, -70, 0, 23),
		TextColor3 = Theme.Danger,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 15,
	})
	local locked = Screen.label(footer, "Locked in", {
		Visible = false,
		TextColor3 = Theme.Mint,
		Position = UDim2.fromOffset(62, 28),
		Size = UDim2.new(1, -70, 0, 44),
	})
	local inputPosition = UDim2.fromOffset(62, 32)
	local input: TextBox = Ui.make("TextBox", {
		Name = "Guess",
		ClearTextOnFocus = false,
		MultiLine = false,
		TextWrapped = false,
		Text = "",
		TextTruncate = Enum.TextTruncate.AtEnd,
		Font = Theme.BodyBold,
		PlaceholderText = "Type one answer...",
		PlaceholderColor3 = Theme.MutedOnDark,
		TextColor3 = Theme.InkOnDark,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundColor3 = Theme.PanelDeep,
		Parent = footer,
		Position = inputPosition,
		Size = UDim2.new(1, -151, 0, 44),
	}, { Ui.corner(), Ui.stroke(Theme.GoldEdge, 2), Ui.padding(6) })
	local hint = Screen.label(root, "", {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Visible = false,
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Slate,
		TextWrapped = true,
		TextColor3 = Theme.Mint,
		MaxTextSize = 14,
	})
	Ui.corner(6).Parent = hint

	local answered, active = false, true
	local hasHint, compactPrompt = false, false
	local positionDock: () -> ()
	local animateFrame: ((number) -> ())? = nil
	local frameHolder: Frame? = nil
	local function showHint()
		hint.Visible = hasHint and (not compactPrompt or not bounceLine.Visible)
	end
	local lastSubmit, bounceAt = -math.huge, -math.huge
	local submittedText: string? = nil
	local lastShake = 0
	local function canAnswer(): boolean
		return active and not answered and canFocus() and workspace:GetServerTimeNow() < payload.endsAt
	end
	local function focus()
		if canAnswer() then
			input:CaptureFocus()
		end
	end
	local function sendGuess()
		local now = workspace:GetServerTimeNow()
		if canAnswer() and now - lastSubmit >= Config.SubmitDebounce and input.Text:find("%S") then
			lastSubmit = now
			bounceLine.Visible = false
			showHint()
			submittedText = input.Text
			Remotes.Submit:FireServer(payload.promptId, input.Text)
		end
	end
	local submit = Screen.button(
		footer,
		"ASCEND",
		sendGuess,
		{ Size = UDim2.fromOffset(73, 44), Position = UDim2.new(1, -81, 0, 32) }
	)
	Screen.accent(submit, Theme.Gold)

	local function lock(message: string?)
		if not answered and not payload.answered then
			Sounds.play("submit")
		end
		answered = true
		hasHint = false
		locked.Text = message or "Locked in"
		locked.Visible = true
		input.Visible, submit.Visible, boosts.Visible, bounceLine.Visible, hint.Visible =
			false, false, false, false, false
		input:ReleaseFocus()
		positionDock()
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		if #input.Text > Config.MaxAnswerLength then
			local cutoff = utf8.offset(input.Text, 0, Config.MaxAnswerLength + 1)
				or Config.MaxAnswerLength + 1
			input.Text = input.Text:sub(1, cutoff - 1)
		end
	end)
	input.Focused:Connect(function()
		if not active then
			return
		end
		ContextActionService:BindActionAtPriority(CONFIRM_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				sendGuess()
			end
			return Enum.ContextActionResult.Sink
		end, false, 2001, Enum.KeyCode.ButtonR2)
	end)
	input.FocusLost:Connect(function(enter)
		if not active then
			return
		end
		ContextActionService:UnbindAction(CONFIRM_ACTION)
		if enter then
			sendGuess()
		end
	end)
	task.defer(focus)

	local width, height, safeTop, safeBottom = 0, 0, 0, 0
	local left, right, cardWidth, preferredHeight = 0, 0, 0, 88
	local minY, maxY = 0, 0
	local mascotCenter, cardOffset, cardX, lastY = 0, 0, 0, -1
	local function positionPrompt()
		local y = math.clamp(math.round(mascotCenter + cardOffset), minY, maxY)
		if y ~= lastY then
			lastY = y
			prompt.Position = UDim2.new(0.5, cardX, 0, y)
		end
	end

	positionDock = function()
		if width <= 0 then
			return
		end
		local keyboard = UserInputService.OnScreenKeyboardPosition
		local keyboardHeight = UserInputService.OnScreenKeyboardSize.Y
		local bottom = safeBottom
		if UserInputService.OnScreenKeyboardVisible then
			local lift = if keyboard.Y > 0 then height - keyboard.Y else keyboardHeight
			bottom = math.clamp(
				math.max(bottom, lift + 6),
				safeBottom,
				math.max(safeBottom, height - DOCK_HEIGHT - 8)
			)
		end
		local footerTop = height - bottom - DOCK_HEIGHT
		local offset = (left - right) / 2
		footer.Position = UDim2.new(0.5, offset, 1, -bottom)
		local cardHeight
		minY, maxY, cardHeight, compactPrompt =
			Round.promptVertical(safeTop, footerTop, preferredHeight, hasHint)
		prompt.Visible = cardHeight >= 13
		prompt.ClipsDescendants = compactPrompt
		prompt.Size = UDim2.fromOffset(cardWidth, cardHeight)
		if frameHolder then
			frameHolder.Visible = not compactPrompt
		end
		caption.Visible = not compactPrompt
		question.Position = UDim2.fromOffset(if compactPrompt then 8 else 12, if compactPrompt then 2 else 29)
		question.Size = if compactPrompt
			then UDim2.new(1, if boosts.Visible then -88 else -16, 1, -4)
			else UDim2.new(1, -24, 1, -35)
		local boostHeight = if compactPrompt then math.clamp(cardHeight - 4, 0, 44) else 44
		boostMinimum.MinSize = Vector2.new(Theme.MinTouch, math.min(Theme.MinTouch, boostHeight))
		boosts.Size = UDim2.fromOffset(72, boostHeight)
		boosts.Position = if compactPrompt
			then UDim2.new(1, -78, 0.5, -boostHeight / 2)
			else UDim2.new(1, -78, 0, -21)
		hint.Parent = if compactPrompt then footer else root
		hint.Position = if compactPrompt
			then UDim2.new(0.5, 0, 0, 27)
			else UDim2.new(0.5, offset, 0, footerTop - 5)
		hint.Size = if compactPrompt
			then UDim2.new(1, -16, 0, 23)
			else UDim2.fromOffset(math.min(width - left - right, 710), HINT_HEIGHT)
		showHint()
		positionPrompt()
	end
	if payload.answered then
		lock()
	end
	local keyboardConnections = {}
	for _, property in { "OnScreenKeyboardPosition", "OnScreenKeyboardVisible", "OnScreenKeyboardSize" } do
		table.insert(
			keyboardConnections,
			UserInputService:GetPropertyChangedSignal(property):Connect(positionDock)
		)
	end
	local function cleanup()
		if not active then
			return
		end
		active = false
		input:ReleaseFocus()
		ContextActionService:UnbindAction(CONFIRM_ACTION)
		for _, connection in keyboardConnections do
			connection:Disconnect()
		end
	end
	root.Destroying:Once(cleanup)

	return {
		root = root,
		destroy = function()
			cleanup()
			root:Destroy()
		end,
		lock = lock,
		focus = focus,
		answered = function(): boolean
			return answered or payload.answered == true
		end,
		releaseFocus = function()
			input:ReleaseFocus()
		end,
		bounce = function(message: string)
			if not active or answered then
				return
			end
			bounceLine.Text = message
			bounceLine.Visible = true
			showHint()
			bounceAt = if Screen.reduceMotion then -math.huge else workspace:GetServerTimeNow()
			-- Clear only the guess that bounced, never text typed while it was in flight.
			if input.Text == submittedText then
				input.Text = ""
			end
			focus()
		end,
		update = function(center: number)
			mascotCenter = center
			if animateFrame and not compactPrompt then
				animateFrame(if Screen.reduceMotion then 0 else os.clock())
			end
			positionPrompt()
			local now = workspace:GetServerTimeNow()
			local age = now - bounceAt
			if Screen.reduceMotion then
				bounceAt = -math.huge
			end
			local shake = if not Screen.reduceMotion and age < 0.27
				then math.sin(age * 85) * 5 * (1 - age / 0.27)
				else 0
			if shake ~= lastShake then
				lastShake = shake
				input.Position = inputPosition + UDim2.fromOffset(shake, 0)
			end
			updateTimer(payload.endsAt - now)
		end,
		hint = function(answers: { string })
			hint.Text = "Hint · " .. table.concat(answers, "  /  ")
			hasHint = true
			positionDock()
		end,
		mascotFrame = function(id: string?)
			animateFrame, frameHolder = PromptFrame.attach(prompt, id)
			if frameHolder then
				frameHolder.Visible = not compactPrompt
			end
		end,
		theme = function(id: string)
			local palette = Theme.CardThemes[id]
			tint.Visible = palette ~= nil and id ~= "Parchment"
			if palette then
				tint.BackgroundColor3 = palette.card
			end
		end,
		layout = function(
			viewportWidth: number,
			viewportHeight: number,
			leftInset: number,
			bottomInset: number,
			rightInset: number,
			shelf: number,
			panelX: number?
		): (number, number)
			width, height, left, right = viewportWidth, viewportHeight, leftInset, rightInset
			safeBottom, safeTop = bottomInset, shelf
			local center, scale
			center, scale, preferredHeight, cardOffset = Round.fit(width, height, safeBottom, safeTop)
			cardX, cardWidth = Round.promptHorizontal(width, left, right, panelX)
			footer.Size = UDim2.new(1, -left - right, 0, DOCK_HEIGHT)
			mascotCenter = center
			lastY = -1
			positionDock()
			return center, scale
		end,
	}
end

return Round
