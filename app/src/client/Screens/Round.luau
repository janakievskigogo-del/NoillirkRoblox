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
local Timer = require(script.Parent.Timer)

local DOCK_HEIGHT = 88
local CONFIRM_ACTION = "NoillirkConfirm"
local Round = {}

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
	Screen.label(prompt, promptNumber, {
		Position = UDim2.fromOffset(12, 7),
		Size = UDim2.new(1, -99, 0, 19),
		Font = Theme.Mono,
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
	})
	Screen.label(prompt, payload.text, {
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
		locked.Text = message or "Locked in"
		locked.Visible = true
		input.Visible, submit.Visible, boosts.Visible, bounceLine.Visible, hint.Visible =
			false, false, false, false, false
		input:ReleaseFocus()
	end
	if payload.answered then
		lock()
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
	local left, right, footerTop, cardHeight = 0, 0, 0, 88
	local mascotCenter, cardOffset, cardX, lastY = 0, 0, 0, -1
	local function positionPrompt()
		local latest = footerTop - cardHeight - (if hint.Visible then 57 else 10)
		local y = math.round(
			math.clamp(mascotCenter + cardOffset, math.min(safeTop, latest), math.max(safeTop, latest))
		)
		if y ~= lastY then
			lastY = y
			prompt.Position = UDim2.new(0.5, cardX, 0, y)
		end
	end

	local function positionDock()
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
		footerTop = height - bottom - DOCK_HEIGHT
		local offset = (left - right) / 2
		footer.Position = UDim2.new(0.5, offset, 1, -bottom)
		hint.Position = UDim2.new(0.5, offset, 1, -bottom - DOCK_HEIGHT - 5)
		positionPrompt()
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
			bounceAt = if Screen.reduceMotion then -math.huge else workspace:GetServerTimeNow()
			-- Clear only the guess that bounced, never text typed while it was in flight.
			if input.Text == submittedText then
				input.Text = ""
			end
			focus()
		end,
		update = function(center: number)
			mascotCenter = center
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
			hint.Visible = true
			positionDock()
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
			shelf: number
		): (number, number)
			width, height, left, right = viewportWidth, viewportHeight, leftInset, rightInset
			safeBottom, safeTop = bottomInset, shelf
			local sideBySide = width >= 770
			cardHeight = if height < 460 then 67 elseif height < 620 then 88 else 108
			local available = width - left - right
			local cardWidth = if sideBySide
				then math.min(available / 2 - 105, 440)
				else math.min(available - 60, 515)
			cardX = if sideBySide then 75 + cardWidth / 2 else (left - right) / 2 - 21
			prompt.Size = UDim2.fromOffset(cardWidth, cardHeight)
			footer.Size = UDim2.new(1, -left - right, 0, DOCK_HEIGHT)
			hint.Size = UDim2.fromOffset(math.min(available, 710), 45)
			local answerTop = height - safeBottom - DOCK_HEIGHT
			local scale =
				math.clamp((answerTop - safeTop - (if sideBySide then 0 else cardHeight) - 12) / 215, 0.22, 1)
			cardOffset = if sideBySide then -cardHeight / 2 else 34 * scale + 12
			local bottom = answerTop - 10 - cardHeight - cardOffset
			local center = math.min(math.max(safeTop + 116 * scale, height * 0.45), bottom)
			mascotCenter = center
			lastY = -1
			positionDock()
			return center, scale
		end,
	}
end

return Round
