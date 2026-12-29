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
local STACK_HEIGHT = 120 -- the answer box with ASCEND under it, plus MESSAGE_HEIGHT for a hint or a bounce
local MESSAGE_HEIGHT = 28
local TOOLBAR_ROW = 56 -- the menu and sound buttons, the only HUD left on a tight upright phone
local HINT_HEIGHT = 45
local FADE_SECONDS = 0.18
local FRAME_PADDING = PromptFrame.outset
local FRAME_THICK = 9 -- the bars of the mascots' own frames
local CONFIRM_ACTION = "NoillirkConfirm"
-- The question's wooden board (Skin "board") reaches eight cells past the card, its ornaments up to eight more.
local BOARD_REACH = 8
local BOARD_ROOM = 66
local Round = {}

function Round.sideBySide(width: number): boolean
	return width >= 1080
end

-- Typing on a phone held upright: the question takes the whole width, with Boosts on its top edge, and ASCEND moves
-- under the answer box where Roblox's capture buttons would cover it.
function Round.upright(width: number, height: number): boolean
	return Screen.skin ~= nil and Screen.keyboardHeight > 0 and width < 600 and height > width
end

-- The keyboard leaves too little room below the HUD for the question and the answer row.
function Round.tight(width: number, height: number, stage: number): boolean
	local need = if Round.upright(width, height) then 245 else 155
	return Screen.keyboardHeight > 0 and height - Screen.keyboardHeight < stage + need
end

-- lip: how far a frame reaches past the card on every side.
function Round.fit(height: number, bottom: number, shelf: number, lip: number?): (number, number, number)
	local frame = 2 * (lip or 0)
	local cardHeight = math.round(math.clamp(67 + (height - 350) * 0.14, 64, 108))
	local answerTop = height - bottom - DOCK_HEIGHT
	local scale = math.clamp((answerTop - shelf - cardHeight - 12 - frame) / 215, 0.22, 1)
	local center = math.min(math.max(shelf + 116 * scale, height * 0.45), answerTop - 10 - cardHeight - frame)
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
	local duel = payload.ranked ~= nil
	local framed = Screen.skin ~= nil
	local padding = if framed then BOARD_ROOM else FRAME_PADDING
	local Toolbar = if framed then require(script.Parent.Toolbar) else nil :: any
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
		Position = UDim2.fromOffset(padding, padding),
		BackgroundColor3 = Theme.PromptFill,
		Skin = false,
	}, Theme.PromptEdge)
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
	-- Framed: the prompt number on a sign over the top beam, and what scores best under the question.
	local rare = payload.settings ~= nil and payload.settings.scoring == "Rare"
	local sign: Frame? = nil
	local tip: TextLabel? = nil
	local signWords = (
		if payload.total == 0 then `PROMPT {payload.round}` else `PROMPT {payload.round} OF {payload.total}`
	) .. (if rare then " · RARE" else " · CROWD")
	if framed and not duel then
		sign = Screen.sign(
			prompt,
			signWords,
			{ Name = "PromptSign", MaxTextSize = 14, SkinOptions = { deco = 0, seed = 2 } }
		)
		tip = Screen.label(
			prompt,
			if rare then "Rare answers climb higher" else "Popular answers climb higher",
			{
				Name = "Tip",
				AnchorPoint = Vector2.new(0.5, 1),
				Font = Theme.Body,
				MaxTextSize = 15,
			}
		)
		Screen.tint(tip :: TextLabel)
	end
	local boosts = if duel
		then nil
		else Screen.button(prompt, if framed then "BOOSTS" else "Boosts", openBoosts, {
			Name = "Boosts",
			Size = UDim2.fromOffset(72, 44),
			Position = UDim2.new(1, -78, 0, -21),
			ZIndex = 3,
		})

	if boosts and framed then
		Toolbar.mark(boosts, "bolt")
	end

	local reminder
	if duel then
		caption.Text = `PROMPT {payload.round} OF {payload.total} · CROWD`
		caption.Size = UDim2.new(0.5, -14, 0, 20)
		reminder = Screen.label(prompt, "Popular answers score higher", {
			Position = UDim2.new(0.5, 0, 0, 7),
			Size = UDim2.new(0.5, -14, 0, 20),
			MaxTextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme.MutedOnDark,
		})
	end
	local footer = Screen.panel(root, {
		Name = "Answers",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Theme.Slate,
		SkinOptions = { deco = 1, seed = 3, critter = not duel },
	}, Theme.GoldEdge)
	Ui.make(
		"UISizeConstraint",
		{ MaxSize = Vector2.new(if framed then 744 else 710, STACK_HEIGHT + MESSAGE_HEIGHT), Parent = footer }
	)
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
	Screen.dress(input, "well", { edge = "#c98a22" })
	if framed then
		local inset = input:FindFirstChildOfClass("UIPadding") :: UIPadding
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, 14), UDim.new(0, 12)
	end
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
	if framed then
		Ui.make("UIPadding", {
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
			Parent = hint,
		})
	end

	local locked
	if duel then
		locked = Screen.frame(footer, { Name = "Locked", Size = UDim2.fromScale(1, 1), Visible = false })
		Screen.label(locked, "LOCKED IN", {
			Position = UDim2.fromScale(0, 0.13),
			Size = UDim2.fromScale(1, 0.4),
			Font = Theme.Title,
			MaxTextSize = 25,
			TextColor3 = Theme.LobbyCyan,
		})
		Screen.label(
			locked,
			"Revealing both answers…",
			{ Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromScale(1, 0.3), MaxTextSize = 16 }
		)
	end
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
		if answered and not duel then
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
			if boosts then
				boosts.Interactable = false
				boosts.Selectable = false
			end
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
			Sounds.play("answer_submit")
			bounceLine.Visible = false
			if framed then
				positionDock()
			end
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
	if framed then
		Toolbar.mark(submit, "up")
		local limits = submit:FindFirstChildOfClass("UITextSizeConstraint")
		if limits then
			limits.MaxTextSize = 20
		end
	end
	submit.InputBegan:Connect(function(event)
		if event.UserInputType == Enum.UserInputType.Touch and Screen.keyboardHeight > 0 then
			task.defer(focus)
		end
	end)

	local function lock(message: string?)
		-- A skipped question has its own sound.
		local playSubmit = not answered and not payload.answered and message == "Locked in"
		answered = true
		hasHint = false
		footer.Visible = duel
		if locked then
			locked.Visible = true
			timer.Visible = false
		end
		input.Visible, submit.Visible, bounceLine.Visible, hint.Visible = false, false, false, false
		if not duel then
			closeCard()
		else
			updateCardOpen()
		end
		input:ReleaseFocus()
		if playSubmit then
			Sounds.play("answer_locked")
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
	if not duel or not UserInputService.TouchEnabled then
		task.defer(focus)
	end

	local width, height, safeTop, safeBottom = 0, 0, 0, 0
	local left, right, cardWidth, preferredHeight = 0, 0, 0, 88
	local preferredY, cardX, cardTop, cardLeft = 0, 0, 0, 0
	local laidOutCard = false
	-- How far the question's frame reaches past the card right now.
	local lip = 0
	local uprightCard = false
	-- Gives the card its frame and seats the sign, tip and Boosts on it. The cosmetic mascot frames keep their own.
	local function frameCard(cardHeight: number, crowded: boolean)
		local cell = Screen.cell()
		local cosmetic = frameHolder ~= nil and not compactPrompt
		local board = not cosmetic and not crowded and cardHeight >= 46
		lip = if board then BOARD_REACH * cell elseif cosmetic then PromptFrame.outset else cell
		prompt.ClipsDescendants = compactPrompt and not board
		if not board then
			Screen.dress(prompt, if cosmetic then nil else "plate", { deco = 0, seed = 2 })
			if sign and tip then
				sign.Visible, tip.Visible = false, false
			end
			if compactPrompt then
				question.Position = UDim2.fromOffset(14, 5)
				question.Size = UDim2.new(1, if boosts and cardHeight >= 58 then -132 else -28, 1, -10)
				if boosts then
					boosts.Visible = cardHeight >= 58
					boosts.Size = UDim2.fromOffset(96, 44)
					boosts.Position = UDim2.new(1, -106, 0.5, -22)
				end
				if uprightCard then
					-- Half of Boosts hangs over the top edge, so every line of the question is as wide as the card.
					local top = if boosts then 23 else 10
					prompt.ClipsDescendants = false
					question.Position = UDim2.fromOffset(12, top)
					question.Size = UDim2.new(1, -24, 1, -top - (if boosts then 7 else 11))
					if boosts then
						boosts.Visible = true
						boosts.Position = UDim2.new(1, -106, 0, -24)
					end
				end
			elseif boosts then
				boosts.Size = UDim2.fromOffset(120, 44)
				boosts.Position = UDim2.new(1, -126, 0, -27)
			end
			return
		end
		local wide = cell == 3
		local boostW, boostH = if wide then 123 else 96, if wide then 48 else 44
		Screen.dress(prompt, "board", {
			small = true,
			keepRight = if boosts then math.ceil(boostW / cell) + 4 else nil,
		})
		if duel then
			return
		end
		caption.Visible = false
		local boostX = cardWidth + lip - 2 * cell - boostW
		if boosts then
			boosts.Visible = true
			boosts.Size = UDim2.fromOffset(boostW, boostH)
			boosts.Position = UDim2.fromOffset(boostX, -lip - boostH // 2)
		end
		local signH = if wide then 42 else 28
		if sign then
			-- Phones: the HUD beside it already counts the prompts, so the small sign names only the scoring.
			local words = sign:FindFirstChild("Title")
			if words and words:IsA("TextLabel") then
				words.Text = if wide then signWords elseif rare then "RARE" else "CROWD"
			end
			local half = math.min(if wide then 135 else 94, boostX - cardWidth / 2 - 10)
			sign.Visible = half >= 64
			sign.Size = UDim2.fromOffset(2 * math.floor(half), signH)
			sign.Position = UDim2.new(0.5, 0, 0, -7 * cell)
		end
		local tipH = if cardHeight >= (if wide then 84 else 60) then (if wide then 20 else 16) else 0
		local side = 4 * cell + 6
		local lift = if tipH > 0 and cardHeight >= 90 then 9 else 0
		if tip then
			tip.Visible = tipH > 0
			tip.Size = UDim2.new(1, -2 * side, 0, tipH)
			tip.Position = UDim2.new(0.5, 0, 1, -2 * cell - lift)
		end
		question.TextXAlignment = Enum.TextXAlignment.Center
		question.Position = UDim2.fromOffset(side, 2 * cell)
		question.Size = UDim2.new(1, -2 * side, 1, -4 * cell - tipH - lift)
	end
	-- The dial, the answer box and ASCEND in one row inside the frame, under the message when there is one.
	local function frameDock(dockHeight: number, spare: number, stacked: boolean)
		local cell = Screen.cell()
		local wide = cell == 3
		local size, edge = 21 * cell, if wide then 14 else 8
		local message = bounceLine.Visible or (hasHint and compactPrompt)
		local y = if message then dockHeight - 44 - (if wide then 11 else 7) else (dockHeight - 44) // 2
		local boxLeft = edge + size + 10
		local submitW = (if wide then 136 else 104) + spare
		if stacked then
			y = dockHeight - 110
			submit.Size = UDim2.new(1, -2 * edge, 0, 44)
			submit.Position = UDim2.fromOffset(edge, dockHeight - 54)
		else
			submit.Size = UDim2.fromOffset(submitW, 44)
			submit.Position = UDim2.new(1, -submitW - edge, 0, y)
		end
		inputPosition = UDim2.fromOffset(boxLeft, y)
		input.Position = inputPosition
		input.Size = UDim2.new(1, -boxLeft - edge - (if stacked then 2 else submitW + 10), 0, 44)
		timer.Position = UDim2.fromOffset(edge, y + 22)
		local messageLeft = if stacked then edge + 6 else boxLeft
		bounceLine.Position = UDim2.fromOffset(messageLeft, 3 * cell)
		bounceLine.Size = UDim2.new(1, -messageLeft - edge, 0, y - 3 * cell - 1)
	end

	positionDock = function(forceCardLayout: boolean?)
		if width <= 0 or (answered and laidOutCard and not duel) then
			return
		end
		local keyboard = UserInputService.OnScreenKeyboardPosition
		local keyboardHeight = Screen.keyboardHeight
		local bottom = safeBottom
		local upright = Round.upright(width, height)
		local tight = Round.tight(width, height, safeTop)
		local dockHeight = if (tight or (duel and height < 480))
				and not hasHint
				and not bounceLine.Visible
			then 60
			elseif tight then 80
			else DOCK_HEIGHT
		inputPosition = UDim2.fromOffset(62, dockHeight - 56)
		input.Position = inputPosition
		local extra = if duel and width - left - right > 525 then 20 else 0
		input.Size = UDim2.new(1, -151 - extra, 0, 44)
		submit.Size = UDim2.fromOffset(73 + extra, 44)
		submit.Position = UDim2.new(1, -81 - extra, 0, dockHeight - 56)
		timer.Position = UDim2.fromOffset(5, dockHeight - 34)
		local function liftDock(): number
			if Screen.keyboardHeight > 0 then
				local lift = if keyboard.Y > 0
					then math.max(keyboardHeight, height + root.AbsolutePosition.Y - keyboard.Y)
					else keyboardHeight
				bottom = math.clamp(
					math.max(safeBottom, lift + 6),
					safeBottom,
					math.max(safeBottom, height - dockHeight - 4)
				)
			end
			return height - bottom - dockHeight
		end
		local footerTop = liftDock()
		local function captured(top: number, tall: number): number
			local y = root.AbsolutePosition.Y + top
			return Screen.captures(y, y + tall)
		end
		local stacked = upright and captured(footerTop, dockHeight) > 0
		if stacked then
			dockHeight = STACK_HEIGHT + (if hasHint or bounceLine.Visible then MESSAGE_HEIGHT else 0)
			footerTop = liftDock()
		end
		if framed then
			frameDock(dockHeight, extra, stacked)
		end
		-- The keyboard lifts the answer row to where Roblox's capture buttons float: ASCEND stays clear of them.
		local edge = right
		if Screen.keyboardHeight > 0 and (stacked or width >= 600) then
			edge = math.max(right, captured(footerTop, dockHeight))
		end
		local offset = (left - edge) / 2
		footer.Size = UDim2.new(1, -left - edge, 0, dockHeight)
		footer.Position = UDim2.new(0.5, offset, 1, -bottom)
		if not closing or forceCardLayout then
			local minY, maxY, cardHeight, compact =
				Round.promptVertical(if tight then 2 else safeTop, footerTop, preferredHeight, hasHint)
			compactPrompt = compact or tight or width < 640 or height < 420
			cardTop = math.clamp(math.round(preferredY), minY, maxY)
			uprightCard = upright
			if uprightCard then
				local first = math.ceil((if tight then TOOLBAR_ROW else safeTop) + (if boosts then 24 else 4))
				local last = math.floor(footerTop - 14)
				cardHeight = math.clamp(last - first, 0, preferredHeight)
				cardTop = last - cardHeight
				local cardEdge = math.max(right, captured(cardTop - 24, cardHeight + 24))
				cardX, cardWidth = (left - cardEdge) / 2, width - left - cardEdge
			end
			cardLeft = width / 2 + cardX - cardWidth / 2
			laidOutCard = true
			card.Position = UDim2.new(0.5, cardX, 0, cardTop - padding)
			card.Size = UDim2.fromOffset(cardWidth + 2 * padding, cardHeight + 2 * padding)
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
			if boosts then
				boosts.Visible = cardHeight >= 46
				if not boosts.Visible then
					question.Size = UDim2.new(1, -16, 1, -4)
				end
				boosts.Position = if compactPrompt
					then UDim2.new(1, -78, 0.5, -22)
					else UDim2.new(1, -78, 0, -21)
			else
				local header = cardHeight >= 70 and width >= 425
				caption.Visible = header
				local cy = math.max(5, (cardHeight - 76) / 2)
				local pad = if framed then (if compact or tight then 16 else 26) else 12
				caption.Position = UDim2.fromOffset(if framed then pad else 14, cy)
				if reminder then
					reminder.Visible = header
					reminder.Position = UDim2.new(0.5, if framed then 14 - pad else 0, 0, cy)
				end
				question.Position = UDim2.fromOffset(pad, if header then cy + 23 else 2)
				question.Size = UDim2.new(
					1,
					-2 * pad,
					0,
					if header then math.min(57, cardHeight - cy - 25) else cardHeight - 4
				)
			end
			if framed then
				frameCard(cardHeight, compact or tight or upright)
			end
		end
		hint.Parent = if compactPrompt then footer else root
		if framed then
			Screen.dress(hint, if compactPrompt then nil else "plate", { deco = 0, seed = 6 })
		end
		hint.Position = if compactPrompt
			then UDim2.new(0.5, 0, 0, 27)
			else UDim2.new(0.5, offset, 0, footerTop - 5)
		hint.Size = if compactPrompt
			then UDim2.new(1, -16, 0, 23)
			else UDim2.fromOffset(math.min(width - left - edge, 710), HINT_HEIGHT)
		if framed and compactPrompt then
			hint.Position = UDim2.new(0.5, 0, 0, if stacked then 34 else 29)
			hint.Size = UDim2.new(1, -28, 0, if stacked then 26 else 22)
		elseif framed then
			hint.Position = UDim2.new(0.5, offset, 0, footerTop - 9)
		end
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
		-- Left, width, top, where a pet waits over it and the upper edge of its frame, on which things can stand.
		cardBounds = function(): (number, number, number, number, number)
			local own = frameHolder ~= nil and frameHolder.Visible
			return cardLeft, cardWidth, cardTop, cardTop - lip, cardTop - (if own then FRAME_THICK else lip)
		end,
		-- The top of the sign and Boosts on the card's edge, in screen pixels, or nil when neither shows.
		tabsTop = function(): number?
			local y = math.huge
			if sign and sign.Visible then
				y = sign.AbsolutePosition.Y
			end
			if boosts and boosts.Visible then
				y = math.min(y, boosts.AbsolutePosition.Y)
			end
			return if y < math.huge then y else nil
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
			Sounds.play("answer_bounce")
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
		-- Share of the answer clock left.
		clock = function(): number
			local total = payload.answerDuration or (payload.settings or {}).seconds or Config.RoundSeconds
			return math.clamp((payload.endsAt - workspace:GetServerTimeNow()) / math.max(total, 1), 0, 1)
		end,
		hint = function(answers: { string })
			if answered or duel then
				return
			end
			hint.Text = "Hint · " .. table.concat(answers, "  /  ")
			hasHint = true
			Sounds.play("hint_twinkle")
			positionDock()
		end,
		mascotFrame = function(id: string?)
			if duel then
				return
			end
			animateFrame, frameHolder = PromptFrame.attach(prompt, id)
			if frameHolder then
				frameHolder.Visible = not compactPrompt
			end
			positionDock(true)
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
			local reach = if framed and not duel then BOARD_REACH * Screen.cell() else 0
			center, scale, preferredHeight = Round.fit(height, safeBottom, safeTop, reach)
			preferredY = center + 70 * scale + 12 + reach
			if duel or not answered or not laidOutCard then
				cardX, cardWidth = Round.promptHorizontal(width, left, right + rulerWidth, panelX)
				if duel then
					preferredHeight = if height < 480 then 73 else math.min(135, math.floor(height * 0.21))
					preferredY = if height < 480
						then height - bottomInset - 70 - preferredHeight
						else math.min(
							height - bottomInset - DOCK_HEIGHT - preferredHeight - 12,
							height * 0.53
						)
					-- On phones the board's posts stop short of the height pole.
					local slim = framed and height < 480
					cardWidth = math.min(
						if slim then 508 else 561,
						width
							- (if slim then 60 else 0)
							- left
							- right
							- (
								if width > 800
									then 0
									elseif width < 450 then 0
									else math.min(150, rulerWidth * 2)
							)
					)
				end
				if Round.tight(width, height, safeTop) then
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
