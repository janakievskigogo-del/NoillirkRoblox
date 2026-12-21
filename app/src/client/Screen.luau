--!strict

local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

-- pressed: the last Screen.button activated, so a modal can find the trigger that opened it.
local Screen = { keyboardHeight = 0, reduceMotion = false, pressed = nil :: TextButton? }
local buttonColors: { [TextButton]: (Color3) -> () } = {}

function Screen.frame(parent: Instance, props: { [string]: any }?): Frame
	local values: { [string]: any } = { Parent = parent, BackgroundTransparency = 1, BorderSizePixel = 0 }
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	return Ui.make("Frame", values)
end

-- Screen dimensions are already device-safe. Only reserve the core bar once.
-- The numeric scale interpolates between phone and desktop design sizes.
export type Metrics = {
	width: number,
	height: number,
	top: number,
	scale: number,
	barStart: number,
	gearX: number,
	barY: number,
	free: number,
	padding: number,
}
function Screen.measure(gui: ScreenGui): Metrics
	local inset, lower = GuiService:GetGuiInset()
	local bar = GuiService.TopbarInset
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else gui.AbsoluteSize
	local w = gui.AbsoluteSize.X
	local edge = math.min(w, bar.Max.X) - 8
	local start = math.max(inset.X, bar.Min.X) + 8
	local fits = edge - start >= 44 and bar.Height >= 44
	local top = math.max(inset.Y, bar.Max.Y)
	local y = top + (if fits then 0 else 52)
	local h = math.max(0, gui.AbsoluteSize.Y - y - lower.Y)
	local scale = math.clamp(math.min(viewport.X / 1024, viewport.Y / 720), 0.5, 1)
	return {
		width = w,
		height = h,
		top = y,
		scale = scale,
		barStart = start,
		gearX = if fits then edge - 44 else w - 56,
		barY = if fits then math.max(0, bar.Min.Y) + (bar.Height - 44) / 2 else top + 4,
		free = if fits then edge - start else 0,
		padding = math.round(4 + 8 * scale),
	}
end

-- Even display orders hold input. Odd orders hold only full-bleed visuals
-- immediately behind the matching layer, including during nested modals.
function Screen.backdrop(owner: GuiObject, color: Color3, transparency: number): Frame
	local layer = assert(owner:FindFirstAncestorWhichIsA("ScreenGui"))
	local gui: ScreenGui = Ui.make("ScreenGui", {
		Name = owner.Name .. "Backdrop",
		DisplayOrder = layer.DisplayOrder - 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = layer.Parent,
	})
	local fill = Screen.frame(gui, {
		Name = "DimShade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		Interactable = false,
	})
	local connections: { RBXScriptConnection } = {}
	local function update()
		local visible = layer.Enabled
		local node: Instance? = owner
		while node and node ~= layer do
			if node:IsA("GuiObject") and not node.Visible then
				visible = false
				break
			end
			node = node.Parent
		end
		gui.Enabled = visible and node == layer
	end
	local node: Instance? = owner
	while node and node ~= layer do
		if node:IsA("GuiObject") then
			table.insert(connections, node:GetPropertyChangedSignal("Visible"):Connect(update))
		end
		node = node.Parent
	end
	table.insert(connections, layer:GetPropertyChangedSignal("Enabled"):Connect(update))
	owner.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end)
	update()
	return fill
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

-- TextScaled forces wrapping. Fit changing numeric values to one line instead.
function Screen.singleLine(label: TextLabel)
	local limits = assert(label:FindFirstChildOfClass("UITextSizeConstraint"))
	local function fit()
		local width = label.AbsoluteSize.X
		local font = if label.Font == Enum.Font.Unknown then Theme.Mono else label.Font
		local size =
			math.max(limits.MinTextSize, math.min(limits.MaxTextSize, math.floor(label.AbsoluteSize.Y)))
		while
			size > limits.MinTextSize
			and TextService:GetTextSize(label.Text, size, font, Vector2.new(4096, 100)).X > width
		do
			size -= 1
		end
		label.TextSize = size
	end
	label.TextScaled = false
	label.TextWrapped = false
	label:GetPropertyChangedSignal("Text"):Connect(fit)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

-- Keep activation and focus on the full button. Only the painted face is inset.
local faces: { [TextButton]: Frame } = {}
function Screen.slim(button: TextButton, compact: boolean, inset: number?)
	local face = faces[button]
	if not face and not compact then
		return
	end
	if not face then
		face = Screen.frame(button, {
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = button.BackgroundTransparency,
			BackgroundColor3 = button.BackgroundColor3,
		})
		faces[button] = face
		for _, v in button:GetChildren() do
			if v:IsA("UICorner") or v:IsA("UIStroke") then
				v.Parent = face
			end
		end
		button.BackgroundTransparency = 1
		if button.Text ~= "" or button.Name == "Action" then
			local label = Screen.label(face, button.Text, {
				Size = UDim2.new(1, -6, 1, 0),
				Position = UDim2.fromOffset(3, 0),
				Font = button.Font,
				TextColor3 = button.TextColor3,
				MaxTextSize = 16,
				TextWrapped = false,
			})
			button.TextTransparency = 1
			button:GetPropertyChangedSignal("Text"):Connect(function()
				label.Text = button.Text
			end)
			button:GetPropertyChangedSignal("TextColor3"):Connect(function()
				label.TextColor3 = button.TextColor3
			end)
		else
			face.ZIndex = 0
		end
	end
	local pad = if compact then inset or 6 else 0
	face.Size = UDim2.new(
		1,
		if button.Size.X.Scale == 0 and button.Size.X.Offset == 44 then -2 * pad else 0,
		1,
		-2 * pad
	)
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
		local surface: GuiObject = faces[button] or button
		surface.BackgroundColor3 = if pressed
			then baseColor:Lerp(Color3.new(), 0.24)
			elseif over then baseColor:Lerp(Color3.new(1, 1, 1), 0.12)
			else baseColor
		surface.BackgroundTransparency = if over or pressed then 0 else baseTransparency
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
		faces[button] = nil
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
	local stroke = (faces[button] or button):FindFirstChildOfClass("UIStroke")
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

function Screen.horizontal(parent: Instance, size: UDim2, pos: UDim2): ScrollingFrame
	local row = Screen.scroll(parent, size, pos)
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.ScrollBarThickness = 2
	return row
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
		ZIndex = 50,
	})
	Screen.backdrop(shade, Theme.PanelDeep, 0.35)
	local dims = size or Vector2.new(570, 560)
	local panel = Screen.panel(shade, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Slate,
		Active = true, -- sinks clicks so a toggle catcher under the panel only fires outside it
		ZIndex = 2,
	})
	Ui.make("UISizeConstraint", { MaxSize = dims, Parent = panel })
	panel.Size = UDim2.new(1, -24, 1, -24)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	local heading = Screen.label(panel, title, {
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
	local function fitModal()
		local h = shade.AbsoluteSize.Y
		local density = math.clamp((h - 280) / 100, 0, 1)
		local margin = math.round(6 + density * 6)
		local header = math.round(46 + 14 * density)
		panel.Size = UDim2.new(1, -24, 1, -2 * margin)
		heading.Position = UDim2.fromOffset(12, math.round(1 + density * 9))
		body.Position = UDim2.fromOffset(12, header)
		body.Size = UDim2.new(1, -24, 1, -header - margin)
	end
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitModal)
	fitModal()
	return shade, body
end

function Screen.format(number: number): string
	local digits = tostring(math.round(number))
	return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

return Screen
