--!strict

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

-- pressed: the last Screen.button activated, so a modal can find the trigger that opened it.
local Screen = { reduceMotion = false, pressed = nil :: TextButton? }
local buttonColors: { [TextButton]: (Color3) -> () } = {}

function Screen.frame(parent: Instance, props: { [string]: any }?): Frame
	local values: { [string]: any } = { Parent = parent, BackgroundTransparency = 1, BorderSizePixel = 0 }
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	return Ui.make("Frame", values)
end

function Screen.panel(parent: Instance, props: { [string]: any }?, edge: Color3?): Frame
	local frame = Screen.frame(parent, props)
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = if props and props.BackgroundColor3 then props.BackgroundColor3 else Theme.Panel
	Ui.corner(8).Parent = frame
	Ui.stroke(edge or Theme.PanelEdge, 2).Parent = frame
	return frame
end

function Screen.label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local values: { [string]: any } = {
		Text = text,
		Parent = parent,
		TextColor3 = Theme.InkOnDark,
		TextWrapped = false,
		TextScaled = true,
		Font = Theme.BodyBold,
		Size = UDim2.new(1, 0, 0, 24),
	}
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	local max = values.MaxTextSize or 20
	values.MaxTextSize = nil
	local label = Ui.text(values)
	Ui.make("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = max, Parent = label })
	return label
end

function Screen.button(
	parent: Instance,
	text: string,
	action: () -> (),
	props: { [string]: any }?
): TextButton
	local values: { [string]: any } = {
		Text = text,
		Parent = parent,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = Theme.PanelDeep,
		TextColor3 = Theme.InkOnDark,
		TextScaled = true,
		TextWrapped = false,
		Font = Theme.BodyBold,
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	local outlined = values.Outlined ~= false
	values.Outlined = nil
	-- The sound a press makes (a Sounds cue name).
	local cue = values.Cue or "click"
	values.Cue = nil
	local button: TextButton = Ui.make("TextButton", values)
	Ui.corner(if outlined then nil else Theme.MinTouch / 2).Parent = button
	if outlined then
		Ui.stroke().Parent = button
	end
	Ui.make("UISizeConstraint", { MinSize = Vector2.new(Theme.MinTouch, Theme.MinTouch), Parent = button })
	Ui.make("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = 16, Parent = button })
	local baseColor, baseTransparency = button.BackgroundColor3, button.BackgroundTransparency
	local hovered, selected = false, false
	local held: InputObject? = nil
	local release: RBXScriptConnection? = nil
	local gamepad: RBXScriptConnection? = nil

	local function paint()
		local over = button.Interactable and (hovered or selected)
		local pressed = button.Interactable
			and held ~= nil
			and (held.UserInputType ~= Enum.UserInputType.MouseButton1 or hovered)
		button.BackgroundColor3 = if pressed
			then baseColor:Lerp(Color3.new(), 0.24)
			elseif over then baseColor:Lerp(Color3.new(1, 1, 1), 0.12)
			else baseColor
		button.BackgroundTransparency = if over or pressed then 0 else baseTransparency
	end

	local function releasePress()
		if release then
			release:Disconnect()
			release = nil
		end
		held = nil
	end

	local function stopGamepad()
		if gamepad then
			gamepad:Disconnect()
			gamepad = nil
		end
	end

	local function beginPress(input: InputObject)
		if held or not button.Interactable then
			return
		end
		held = input
		hovered = hovered or input.UserInputType == Enum.UserInputType.MouseButton1
		release = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if
				input.UserInputState == Enum.UserInputState.End
				or input.UserInputState == Enum.UserInputState.Cancel
			then
				releasePress()
				paint()
			end
		end)
		paint()
	end

	buttonColors[button] = function(color)
		baseColor = color
		paint()
	end
	button.MouseEnter:Connect(function()
		hovered = true
		paint()
	end)
	button.MouseLeave:Connect(function()
		hovered = false
		paint()
	end)
	button.SelectionGained:Connect(function()
		selected = true
		stopGamepad()
		gamepad = UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.ButtonA then
				beginPress(input)
			end
		end)
		paint()
	end)
	button.SelectionLost:Connect(function()
		selected = false
		stopGamepad()
		if held and held.KeyCode == Enum.KeyCode.ButtonA then
			releasePress()
		end
		paint()
	end)
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			beginPress(input)
		end
	end)
	local lastFired = 0
	button.Activated:Connect(function()
		if os.clock() - lastFired < 0.25 then
			return -- per-button debounce against double taps
		end
		lastFired = os.clock()
		Sounds.play(cue)
		Screen.pressed = button
		action()
	end)
	button.Destroying:Once(function()
		releasePress()
		stopGamepad()
		buttonColors[button] = nil
	end)
	return button
end

function Screen.buttonColors(button: TextButton, background: Color3, text: Color3)
	buttonColors[button](background)
	button.TextColor3 = text
end

function Screen.accent(button: TextButton, color: Color3)
	Screen.buttonColors(button, color, Theme.Ink)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if color == Theme.Gold then Theme.GoldEdge else Theme.Ink
	end
end

function Screen.scroll(parent: Instance, size: UDim2, pos: UDim2?): ScrollingFrame
	return Ui.make("ScrollingFrame", {
		Parent = parent,
		Size = size,
		Position = pos or UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Theme.PanelEdge,
	})
end

function Screen.stack(parent: Instance, padding: number?, gap: number?): UIListLayout
	local layout = Ui.list(Enum.FillDirection.Vertical, gap or 8) :: UIListLayout
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = parent
	if padding then
		Ui.padding(padding).Parent = parent
	end
	return layout
end

function Screen.row(parent: Instance, height: number): Frame
	return Screen.frame(parent, { Size = UDim2.new(1, 0, 0, height) })
end

function Screen.columns(row: GuiObject, children: { GuiObject }, gap: number?)
	local spacing = gap or 6
	for index, child in children do
		child.AnchorPoint = Vector2.zero
		child.Position = UDim2.new((index - 1) / #children, (index - 1) * spacing / #children, 0, 0)
		child.Size = UDim2.new(1 / #children, -spacing * (#children - 1) / #children, 1, 0)
		child.Parent = row
	end
end

function Screen.modal(parent: Instance, title: string, close: (() -> ())?, size: Vector2?): (Frame, Frame)
	local shade = Screen.frame(parent, {
		Name = "Modal",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		BackgroundTransparency = 0.35,
		BackgroundColor3 = Theme.PanelDeep,
		ZIndex = 50,
	})
	local dims = size or Vector2.new(570, 560)
	local panel = Screen.panel(shade, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Slate,
		Active = true, -- sinks clicks so a toggle catcher under the panel only fires outside it
		ZIndex = 2,
	})
	Ui.make("UISizeConstraint", { MaxSize = dims, Parent = panel })
	local function layout()
		local topLeft, bottomRight = GuiService:GetGuiInset()
		local left, top = math.max(12, topLeft.X), math.max(60, topLeft.Y) + 8
		local right, bottom = math.max(12, bottomRight.X), math.max(12, bottomRight.Y)
		panel.Size = UDim2.new(1, -left - right, 1, -top - bottom)
		panel.Position = UDim2.new(0.5, (left - right) / 2, 0.5, (top - bottom) / 2)
	end
	layout()
	local insetConnection = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
	shade.Destroying:Once(function()
		insetConnection:Disconnect()
	end)
	Screen.label(panel, title, {
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		MaxTextSize = 27,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, if close then -78 else -24, 0, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	if close then
		Screen.button(panel, "Close", close, {
			Position = UDim2.new(1, -64, 0, 10),
			Size = UDim2.fromOffset(54, 44),
		})
	end
	local body =
		Screen.frame(panel, { Size = UDim2.new(1, -24, 1, -72), Position = UDim2.fromOffset(12, 60) })
	return shade, body
end

function Screen.format(number: number): string
	local digits = tostring(math.round(number))
	return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

return Screen
