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
local FADE_SECONDS = 0.18
local FRAME_PADDING = PromptFrame.outset
local CONFIRM_ACTION = "NoillirkConfirm"
local Round = {}

function Round.sideBySide(width: number): boolean
	return width >= 1080
end

function Round.fit(height: number, bottom: number, shelf: number): (number, number, number)
	local cardHeight = math.round(math.clamp(67 + (height - 350) * 0.14, 64, 108))
	local answerTop = height - bottom - DOCK_HEIGHT
	local scale = math.clamp((answerTop - shelf - cardHeight - 12) / 215, 0.22, 1)
	local center = math.min(math.max(shelf + 116 * scale, height * 0.45), answerTop - 10 - cardHeight)
	return center, scale, cardHeight
end

function Round.promptHorizontal(width: number, left: number, right: number, panelX: number?): (number, number)
	local rightEdge = math.min(width - right, if panelX then panelX - 6 else width)
	local margin = math.max(left, width - rightEdge) + FRAME_PADDING
	local preferredWidth = math.clamp(width * 0.45, 300, 560)
	local cardWidth = math.max(1, math.floor(math.min(preferredWidth, width - 2 * margin)))
	return 0, cardWidth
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
	canFocus: () -> boolean,
	onCardOpen: ((boolean) -> ())?
)
	local root = Screen.frame(parent, { Name = "Round", Size = UDim2.fromScale(1, 1) })
	local card: CanvasGroup = Ui.make("CanvasGroup", {
		Name = "QuestionCard",
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		GroupTransparency = if Screen.reduceMotion then 0 else 1,
		Visible = false,
	})
	local prompt = Screen.panel(card, {
		Name = "Prompt",
		Position = UDim2.fromOffset(FRAME_PADDING, FRAME_PADDING),
		BackgroundColor3 = Theme.PromptFill,
	}, Theme.PromptEdge)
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
	local closing = false
	local submitting, cardOpen = false, false
	local function updateCardOpen()
		if not onCardOpen then
			return
		end
		local open = active
			and not answered
			and not closing
			and not submitting
			and card.Visible
			and workspace:GetServerTimeNow() < payload.endsAt
			and canFocus()
		if cardOpen ~= open then
			cardOpen = open
			onCardOpen(open)
		end
	end
	local fadeAt = workspace:GetServerTimeNow()
	local fadeFrom = card.GroupTransparency
	local hasCardSpace = false
	local function updateFade(): boolean
		if answered then
			card.GroupTransparency, card.Visible = 1, false
			updateCardOpen()
			return false
		end
		local u = if Screen.reduceMotion
			then 1
			else math.clamp((workspace:GetServerTimeNow() - fadeAt) / FADE_SECONDS, 0, 1)
		local target = if closing then 1 else 0
		card.GroupTransparency = fadeFrom + (target - fadeFrom) * u
		card.Visible = hasCardSpace and (not closing or card.GroupTransparency < 1)
		updateCardOpen()
		return card.Visible
	end
	local function closeCard(): boolean
		if not closing then
			fadeFrom, fadeAt = card.GroupTransparency, workspace:GetServerTimeNow()
			closing = true
			boosts.Interactable = false
			boosts.Selectable = false
		end
		return updateFade()
	end
	local hasHint, compactPrompt = false, false
	local positionDock: (boolean?) -> ()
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
		if canAnswer() and not input:IsFocused() then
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
			submitting = true
			updateCardOpen()
			Remotes.Submit:FireServer(payload.promptId, input.Text)
			if UserInputService.TouchEnabled then
				task.defer(focus)
			end
		end
	end
	local submit = Screen.button(
		footer,
		"ASCEND",
		sendGuess,
		{ Size = UDim2.fromOffset(73, 44), Position = UDim2.new(1, -81, 0, 32) }
	)
	Screen.accent(submit, Theme.Gold)
	submit.InputBegan:Connect(function(event)
		if event.UserInputType == Enum.UserInputType.Touch and Screen.keyboardHeight > 0 then
			task.defer(focus)
		end
	end)

	local function lock(_message: string?)
		local playSubmit = not answered and not payload.answered
		answered = true
		hasHint = false
		footer.Visible = false
		input.Visible, submit.Visible, bounceLine.Visible, hint.Visible = false, false, false, false
		closeCard()
		input:ReleaseFocus()
		if playSubmit then
			Sounds.play("submit")
		end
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
			if UserInputService.TouchEnabled and not submitting then
				task.defer(focus)
			end
		end
	end)
	task.defer(focus)

	local width, height, safeTop, safeBottom = 0, 0, 0, 0
	local left, right, cardWidth, preferredHeight = 0, 0, 0, 88
	local preferredY, cardX, cardTop, cardLeft = 0, 0, 0, 0
	local laidOutCard = false

	positionDock = function(forceCardLayout: boolean?)
		if width <= 0 or (answered and laidOutCard) then
			return
		end
		local keyboard = UserInputService.OnScreenKeyboardPosition
		local keyboardHeight = Screen.keyboardHeight
		local bottom = safeBottom
		local tight = Screen.keyboardHeight > 0 and height - keyboardHeight < safeTop + 155
		local dockHeight = if tight
				and not hasHint
				and not bounceLine.Visible
			then 60
			elseif tight then 80
			else DOCK_HEIGHT
		inputPosition = UDim2.fromOffset(62, dockHeight - 56)
		input.Position = inputPosition
		submit.Position = UDim2.new(1, -81, 0, dockHeight - 56)
		timer.Position = UDim2.fromOffset(5, dockHeight - 34)
		footer.Size = UDim2.new(1, -left - right, 0, dockHeight)
		if Screen.keyboardHeight > 0 then
			local lift = if keyboard.Y > 0
				then math.max(keyboardHeight, height + root.AbsolutePosition.Y - keyboard.Y)
				else keyboardHeight
			bottom = math.clamp(
				math.max(bottom, lift + 6),
				safeBottom,
				math.max(safeBottom, height - dockHeight - 4)
			)
		end
		local footerTop = height - bottom - dockHeight
		local offset = (left - right) / 2
		footer.Position = UDim2.new(0.5, offset, 1, -bottom)
		if not closing or forceCardLayout then
			local minY, maxY, cardHeight, compact =
				Round.promptVertical(if tight then 2 else safeTop, footerTop, preferredHeight, hasHint)
			compactPrompt = compact or tight or width < 640 or height < 420
			cardTop = math.clamp(math.round(preferredY), minY, maxY)
			cardLeft = width / 2 + cardX - cardWidth / 2
			laidOutCard = true
			card.Position = UDim2.new(0.5, cardX, 0, cardTop - FRAME_PADDING)
			card.Size = UDim2.fromOffset(cardWidth + 2 * FRAME_PADDING, cardHeight + 2 * FRAME_PADDING)
			hasCardSpace = cardHeight >= 13
			updateFade()
			prompt.ClipsDescendants = compactPrompt
			prompt.Size = UDim2.fromOffset(cardWidth, cardHeight)
			if frameHolder then
				frameHolder.Visible = not compactPrompt
			end
			caption.Visible = not compactPrompt
			question.Position =
				UDim2.fromOffset(if compactPrompt then 8 else 12, if compactPrompt then 2 else 29)
			question.Size = if compactPrompt then UDim2.new(1, -88, 1, -4) else UDim2.new(1, -24, 1, -35)
			boosts.Visible = cardHeight >= 46
			if not boosts.Visible then
				question.Size = UDim2.new(1, -16, 1, -4)
			end
			boosts.Position = if compactPrompt then UDim2.new(1, -78, 0.5, -22) else UDim2.new(1, -78, 0, -21)
		end
		hint.Parent = if compactPrompt then footer else root
		hint.Position = if compactPrompt
			then UDim2.new(0.5, 0, 0, 27)
			else UDim2.new(0.5, offset, 0, footerTop - 5)
		hint.Size = if compactPrompt
			then UDim2.new(1, -16, 0, 23)
			else UDim2.fromOffset(math.min(width - left - right, 710), HINT_HEIGHT)
		showHint()
	end
	if payload.answered then
		lock()
	end
	local function cleanup()
		if not active then
			return
		end
		active = false
		updateCardOpen()
		input:ReleaseFocus()
		ContextActionService:UnbindAction(CONFIRM_ACTION)
	end
	root.Destroying:Once(cleanup)

	return {
		root = root,
		destroy = function()
			cleanup()
			root:Destroy()
		end,
		lock = lock,
		retire = function(): boolean
			local fading = closeCard()
			cleanup()
			footer.Visible, hint.Visible = false, false
			return fading
		end,
		updateFade = updateFade,
		cardBounds = function(): (number, number, number)
			return cardLeft, cardWidth, cardTop
		end,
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
			submitting = false
			updateCardOpen()
			bounceLine.Text = message
			bounceLine.Visible = true
			positionDock()
			bounceAt = if Screen.reduceMotion then -math.huge else workspace:GetServerTimeNow()
			-- Clear only the guess that bounced, never text typed while it was in flight.
			if input.Text == submittedText then
				input.Text = ""
			end
			focus()
		end,
		update = function()
			if updateFade() and animateFrame and not compactPrompt then
				animateFrame(if Screen.reduceMotion then 0 else os.clock())
			end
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
			if answered then
				return
			end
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
			rulerWidth: number,
			panelX: number?
		): (number, number)
			width, height, left, right = viewportWidth, viewportHeight, leftInset, rightInset
			safeBottom, safeTop = bottomInset, shelf
			local center, scale
			center, scale, preferredHeight = Round.fit(height, safeBottom, safeTop)
			preferredY = center + 70 * scale + 12
			if not answered or not laidOutCard then
				cardX, cardWidth = Round.promptHorizontal(width, left, right + rulerWidth, panelX)
				if Screen.keyboardHeight > 0 and height - Screen.keyboardHeight < safeTop + 155 then
					-- The pause and sound buttons flank the question, with readouts on wider screens.
					cardWidth = math.min(520, width - (if width >= 640 then 384 else 136))
				end
			end
			positionDock(true)
			return center, scale
		end,
	}
end

return Round
