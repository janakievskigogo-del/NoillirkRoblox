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

local Round = {}

function Round.create(
	parent: Instance,
	payload: { [string]: any },
	openBoosts: () -> (),
	canFocus: () -> boolean
)
	local root = Screen.frame(parent, { Name = "Round", Size = UDim2.fromScale(1, 1) })
	local prompt = Screen.frame(root, {
		Name = "Prompt",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.PromptFill,
	})
	Ui.corner(6).Parent = prompt
	Ui.stroke(Theme.PromptEdge, 1).Parent = prompt
	local tint = Screen.frame(prompt, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.87,
		Visible = false,
	})
	Ui.corner(6).Parent = tint
	Ui.make("UIGradient", { Transparency = NumberSequence.new(1, 0), Parent = tint })
	Screen.label(prompt, string.upper(payload.category), {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 18),
		MaxTextSize = 13,
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	Screen.label(prompt, payload.text, {
		Position = UDim2.fromOffset(14, 27),
		Size = UDim2.new(1, -28, 1, -53),
		MaxTextSize = 28,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	Screen.label(
		prompt,
		if payload.settings.scoring == "Crowd"
			then "Popular picks lift you higher."
			else "Rare picks lift you higher.",
		{
			Position = UDim2.new(0, 14, 1, -24),
			Size = UDim2.new(1, -28, 0, 18),
			MaxTextSize = 15,
			TextColor3 = Theme.MutedOnDark,
			TextXAlignment = Enum.TextXAlignment.Left,
		}
	)
	local footer = Screen.panel(
		root,
		{ Name = "Answers", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.new(1, -28, 0, 68) },
		Theme.GoldEdge
	)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(710, 68), Parent = footer })
	local timer, updateTimer = Timer.create(footer)
	local locked = Screen.label(footer, "Locked in", {
		Visible = false,
		TextColor3 = Theme.Mint,
		Size = UDim2.new(1, -115, 1, 0),
		Position = UDim2.fromOffset(84, 0),
	})
	local input: TextBox = Ui.make("TextBox", {
		Name = "Guess",
		ClearTextOnFocus = false,
		MultiLine = false,
		TextWrapped = false,
		Text = "",
		Font = Theme.BodyBold,
		PlaceholderText = "Your best guess...",
		PlaceholderColor3 = Theme.MutedOnDark,
		TextColor3 = Theme.InkOnDark,
		TextSize = 18,
		BackgroundColor3 = Theme.PanelDeep,
		Parent = footer,
		Size = UDim2.new(1, -184, 0, 44),
	}, { Ui.corner(), Ui.stroke(Theme.GoldEdge, 2), Ui.padding(6) })
	local pass: TextButton
	local submit: TextButton
	local hint = Screen.panel(
		root,
		{ Size = UDim2.new(1, -112, 0, 52), AnchorPoint = Vector2.new(0.5, 1), Visible = false },
		Theme.Mint
	)
	Ui.make("UISizeConstraint", { MaxSize = Vector2.new(568, 52), Parent = hint })
	local hintText = Screen.label(hint, "", {
		TextWrapped = true,
		TextColor3 = Theme.Mint,
		Size = UDim2.new(1, -12, 1, -6),
		Position = UDim2.fromOffset(6, 3),
		MaxTextSize = 15,
	})
	local boosts = Screen.button(
		root,
		"Boosts",
		openBoosts,
		{ AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(75, 44) }
	)
	local answered = false
	local lastAction = 0

	local function lock(message: string)
		if not answered and message == "Locked in" then
			Sounds.play("submit")
		end
		answered = true
		locked.Text = message
		locked.Visible = true
		input.Visible, pass.Visible, submit.Visible, boosts.Visible = false, false, false, false
		input:ReleaseFocus()
	end

	local function canAnswer(): boolean
		local time = workspace:GetServerTimeNow()
		if answered or time >= payload.endsAt or time - lastAction < 0.3 then
			return false
		end
		lastAction = time
		return true
	end

	local function sendGuess()
		if input.Text:find("%S") and canAnswer() then
			Remotes.Submit:FireServer(payload.promptId, input.Text)
		end
	end

	pass = Screen.button(footer, "Pass", function()
		if canAnswer() then
			Remotes.Pass:FireServer(payload.promptId)
		end
	end, { Size = UDim2.fromOffset(54, 44) })
	submit = Screen.button(footer, "→", sendGuess, { Size = UDim2.fromOffset(48, 44) })
	Screen.accent(submit, Theme.Gold)
	pass.Position = UDim2.fromOffset(8, 12)
	timer.Position = UDim2.fromOffset(65, 34)
	input.Position = UDim2.fromOffset(120, 12)
	submit.Position = UDim2.new(1, -56, 0, 12)

	input:GetPropertyChangedSignal("Text"):Connect(function()
		if #input.Text > Config.MaxAnswerLength then
			local cutoff = utf8.offset(input.Text, 0, Config.MaxAnswerLength + 1)
				or Config.MaxAnswerLength + 1
			input.Text = input.Text:sub(1, cutoff - 1)
		end
	end)
	input.FocusLost:Connect(function(enter)
		if enter then
			sendGuess()
		end
	end)
	-- CaptureFocus works on touch as well. The keyboard signal adjusts the answer bar while it is open.
	task.defer(function()
		if root.Parent and not answered and canFocus() then
			input:CaptureFocus()
		end
	end)
	if payload.answered then
		lock("Locked in")
	end

	local height, safeY, stageTop = 600, 60, 145
	local right, keyboardBottom, footerTop = 10, 14, 518
	local cardHeight, cardX, mascotOffset = 116, 0, 60
	local mascotCenter: number? = nil
	local lastY = -1

	local function positionPrompt()
		local latest = footerTop - cardHeight - (if hint.Visible then 60 else 8)
		local earliest = math.min(stageTop, math.max(safeY + 52, latest))
		local y = math.round(
			math.clamp((mascotCenter or stageTop) + mascotOffset, earliest, math.max(earliest, latest))
		)
		if y ~= lastY then
			lastY = y
			prompt.Position = UDim2.new(0.5, cardX, 0, y)
		end
	end

	local function position()
		local keyboard = UserInputService.OnScreenKeyboardPosition
		local lift = if UserInputService.OnScreenKeyboardVisible and keyboard.Y > 0
			then height - keyboard.Y + 8
			else 0
		local bottom = math.clamp(math.max(keyboardBottom, lift), 8, math.max(8, height - safeY - 85))
		footerTop = height - bottom - 68
		footer.Position = UDim2.new(0.5, 0, 1, -bottom)
		hint.Position = UDim2.new(0.5, -36, 1, -bottom - 74)
		boosts.Position = UDim2.new(1, -right, 1, -bottom - 74)
		positionPrompt()
	end
	local keyboardConnection = UserInputService:GetPropertyChangedSignal("OnScreenKeyboardPosition")
		:Connect(position)
	local visibilityConnection = UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible")
		:Connect(position)
	root.Destroying:Once(function()
		keyboardConnection:Disconnect()
		visibilityConnection:Disconnect()
	end)
	-- Bind a controller confirmation when the text box already has focus.
	input.Focused:Connect(function()
		ContextActionService:BindActionAtPriority("NoillirkConfirm", function(_, state)
			if state == Enum.UserInputState.Begin then
				sendGuess()
			end
			return Enum.ContextActionResult.Sink
		end, false, 2001, Enum.KeyCode.ButtonR2)
	end)
	input.FocusLost:Connect(function()
		ContextActionService:UnbindAction("NoillirkConfirm")
	end)
	root.Destroying:Once(function()
		ContextActionService:UnbindAction("NoillirkConfirm")
	end)

	return {
		root = root,
		lock = lock,
		releaseFocus = function()
			input:ReleaseFocus()
		end,
		update = function(center: number)
			mascotCenter = center
			positionPrompt()
			updateTimer(payload.endsAt - workspace:GetServerTimeNow())
		end,
		hint = function(answers: { string })
			hintText.Text = "Hint · " .. table.concat(answers, "  /  ")
			hint.Visible = true
			position()
		end,
		theme = function(id: string)
			local palette = Theme.CardThemes[id]
			tint.Visible = palette ~= nil and id ~= "Parchment"
			if palette then
				tint.BackgroundColor3 = palette.card
			end
		end,
		layout = function(
			width: number,
			viewportHeight: number,
			topInset: number,
			bottomInset: number,
			rightInset: number,
			shelf: number
		): (number, number)
			local narrow = width < 640
			height, safeY, stageTop = viewportHeight, topInset, shelf
			right = rightInset
			keyboardBottom = math.max(14, bottomInset + 10)
			cardHeight = if height < 460 then 80 elseif height < 600 then 94 else 116
			cardX = if narrow then -28 else 0
			prompt.Size = UDim2.fromOffset(
				math.clamp(width - (if narrow then 102 else 202) - 2 * right, 96, 570),
				cardHeight
			)
			local answerTop = height - keyboardBottom - 68
			local scale = math.clamp((answerTop - stageTop - cardHeight - 16) / 170, 0.25, 1)
			mascotOffset = 50 * scale + 10
			local center = math.min(
				math.max(stageTop + 120 * scale, height * 0.43),
				answerTop - cardHeight - 8 - mascotOffset
			)
			lastY = -1
			mascotCenter = mascotCenter or center
			position()
			return center, scale
		end,
	}
end

return Round
