--!strict

local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

-- pressed: the last Screen.button activated, so a modal can find the trigger that opened it.
-- skin: the location frames (Skin.luau), set once by the client before any screen is built. Without it every box
-- keeps its plain edge.
local Screen = { keyboardHeight = 0, reduceMotion = false, pressed = nil :: TextButton?, skin = nil :: any }
local buttonColors: { [TextButton]: (Color3) -> () } = {}
local SIGN_TEXT = 27
-- Framed buttons in one of the interface's dark neutrals share one navy face, so they stand out from their board.
local FACE = Color3.fromHex("#26334D")
local NEUTRAL = { Theme.PanelDeep, Theme.Slate, Theme.SlateRaised, Theme.LobbyNavy }
local function buttonFace(color: Color3): Color3
	return if table.find(NEUTRAL, color) then FACE else color
end

-- Buttons are plain in every location; bright faces take a stronger light along the top.
local function buttonTone(color: Color3): { [string]: any }
	return { tone = if math.max(color.R, color.G, color.B) < 0.5 then "dark" else "bright" }
end

-- Frames a box: in the location's material ("plate", "board", "rim", "well", "hanger", "pole", "dial", "stall") or as
-- a plain "button".
function Screen.dress(target: GuiObject, kind: string?, options: { [string]: any }?)
	if Screen.skin then
		Screen.skin.dress(target, kind, options)
	end
end

-- Px per art cell (3 on monitors, 2 on phones); 0 without location frames.
function Screen.cell(): number
	return if Screen.skin then Screen.skin.cell() else 0
end

local function capturesOn(): boolean
	local known, shown = pcall(function()
		return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Captures)
	end)
	return known and shown == true
end

-- The lobby hides Roblox's capture buttons; rounds and results show them again.
local capturesHidden = false
function Screen.hideCaptures(hide: boolean)
	if hide == capturesHidden or hide and not capturesOn() then
		return
	end
	local done = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Captures, not hide)
	end)
	if done then
		capturesHidden = hide
	end
end

-- Where a window w px wide sits: the middle, or a little left on phones held sideways, clear of Roblox's floating
-- capture buttons while they show. Also the width it may use there.
function Screen.clear(size: Vector2, w: number): (number, number)
	if size.Y >= 470 or size.X <= size.Y or not capturesOn() then
		return size.X / 2, size.X
	end
	local free = size.X - 118
	return math.min(size.X / 2, math.max(free - w / 2 - 4, w / 2 + 6)), free
end

-- Seated modals, by shade: the modal's own fitting calls these last, so neither undoes the other.
local seats: { [Instance]: () -> () } = setmetatable({}, { __mode = "k" }) :: any

-- Keeps a modal of `dims` clear of Roblox's capture buttons on phones held sideways.
function Screen.seat(shade: Frame, dims: Vector2)
	local panel = shade:FindFirstChild("Panel") :: GuiObject?
	local limit = panel and panel:FindFirstChildOfClass("UISizeConstraint")
	if not panel or not limit then
		return
	end
	local function place()
		local size = shade.AbsoluteSize
		local _, free = Screen.clear(size, 0)
		local reach = 16 * math.max(Screen.cell(), 1)
		local w = math.min(dims.X, free - reach - 10)
		limit.MaxSize = Vector2.new(w, dims.Y)
		panel.Position = UDim2.new(0, (Screen.clear(size, w + reach)), 0.5, panel.Position.Y.Offset)
	end
	seats[shade] = place
	place()
end

-- Px to leave free at the right edge for a strip from `top` to `bottom` (AbsolutePosition heights): Roblox's capture
-- buttons float at half the screen's height, unless the player hid them.
function Screen.captures(top: number, bottom: number): number
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize
	if not view or not capturesOn() then
		return 0
	end
	local middle = view.Y / 2 - GuiService:GetGuiInset().Y
	return if bottom > middle - 75 and top < middle + 75 then 120 else 0
end

-- Keeps text in the location's accent colour.
function Screen.tint(label: TextLabel)
	local skin = Screen.skin
	if skin then
		skin.follow(label, function()
			label.TextColor3 = skin.accent()
		end)
	end
end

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
	barStart: number, -- the free part of the top row, after Roblox's buttons and the Settings gear
	barEnd: number,
	gearX: number,
	barY: number,
	gearY: number, -- level with Roblox's own round buttons, which sit low in their row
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
		barStart = start + 52,
		barEnd = edge,
		gearX = if fits then start else w - 56,
		barY = if fits then math.max(0, bar.Min.Y) + (bar.Height - 44) / 2 else top + 4,
		gearY = if fits then math.max(0, bar.Min.Y) + math.min(12, bar.Height - 44) else top + 4,
		free = if fits then math.max(0, edge - start - 52) else 0,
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

-- Skin (props): the frame piece, "plate" unless given; false leaves the plain edge. SkinOptions: see Skin.Options.
function Screen.panel(parent: Instance, props: { [string]: any }?, edge: Color3?): Frame
	local values = table.clone(props or {})
	local skin, options = values.Skin, values.SkinOptions
	values.Skin, values.SkinOptions = nil, nil
	local frame = Screen.frame(parent, values)
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = if props and props.BackgroundColor3 then props.BackgroundColor3 else Theme.Panel
	Ui.corner(8).Parent = frame
	Ui.stroke(edge or Theme.PanelEdge, 2).Parent = frame
	if skin ~= false then
		Screen.dress(frame, skin or "plate", options or { deco = 0 })
	end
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
	limits:GetPropertyChangedSignal("MaxTextSize"):Connect(fit)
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
		local inside = button:FindFirstChild("FrameInset")
		if inside then
			inside:Destroy()
		end
		local glyph = button:FindFirstChild("Glyph")
		if glyph then
			glyph:Destroy()
		end
		for _, v in button:GetChildren() do
			if v:IsA("UICorner") or v:IsA("UIStroke") then
				v.Parent = face
			end
		end
		button.BackgroundTransparency = 1
		if Screen.skin then
			Screen.skin.move(button, face)
		end
		if button.Text ~= "" or button.Name == "Action" then
			local label = Screen.label(face, button.Text, {
				Size = UDim2.new(1, if Screen.skin then -14 else -6, 1, 0),
				Position = UDim2.fromOffset(if Screen.skin then 7 else 3, 0),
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
	local pad = if compact then (if Screen.skin then 3 else inset or 6) else 0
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
	local skinned = values.Skin ~= false and Screen.skin ~= nil
	values.Outlined, values.Skin = nil, nil
	if skinned then
		values.BackgroundColor3 = buttonFace(values.BackgroundColor3)
	end
	-- The sound a press makes (a SoundList name); without one, a click or whatever its action says (Sounds.instead).
	local cue: string? = values.Cue
	values.Cue = nil
	local button: TextButton = Ui.make("TextButton", values)
	Ui.corner(if outlined then nil else Theme.MinTouch / 2).Parent = button
	if outlined then
		Ui.stroke().Parent = button
	end
	Ui.make("UISizeConstraint", { MinSize = Vector2.new(Theme.MinTouch, Theme.MinTouch), Parent = button })
	Ui.make("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = 16, Parent = button })
	if skinned then
		if values.Text ~= "" then
			-- Keeps the words on the face, off the frame.
			Ui.make("UIPadding", {
				Name = "FrameInset",
				PaddingLeft = UDim.new(0, 9),
				PaddingRight = UDim.new(0, 9),
				Parent = button,
			})
		end
		Screen.dress(button, "button", buttonTone(values.BackgroundColor3))
	end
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
		baseColor = if skinned then buttonFace(color) else color
		if skinned then
			Screen.dress(faces[button] or button, "button", buttonTone(baseColor))
		end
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
		Sounds.press(cue)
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

-- A small name sign, usually over a board's top edge.
function Screen.sign(parent: Instance, text: string, props: { [string]: any }?): (Frame, TextLabel)
	local values: { [string]: any } = { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3 }
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	local size = values.MaxTextSize or SIGN_TEXT
	values.MaxTextSize = nil
	local sign = Screen.panel(parent, values)
	local label = Screen.label(sign, text, {
		Name = "Title",
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		Font = Theme.Title,
		TextColor3 = Theme.Gold,
		MaxTextSize = size,
	})
	return sign, label
end

-- Two ropes (chains, light strings, cables) from the top of the screen down to a hanging sign or board. `inset`
-- is their distance from its sides, `reach` how far above the box its art starts.
function Screen.hang(box: GuiObject, inset: number, reach: number?): { Frame }
	local ropes: { Frame } = {}
	if not Screen.skin then
		return ropes
	end
	for side = 0, 1 do
		local rope = Screen.frame(box, {
			Name = "Rope",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(side, if side == 0 then inset else -inset, 0, 6 - (reach or 0)),
			ZIndex = -6,
		})
		ropes[side + 1] = rope
		Screen.dress(rope, "hanger")
	end
	local function measure()
		local top = GuiService:GetGuiInset().Y
		local length = math.max(0, box.AbsolutePosition.Y + top + 6 - (reach or 0))
		for _, rope in ropes do
			rope.Size = UDim2.fromOffset(5 * Screen.cell(), math.ceil(length / 6) * 6)
		end
	end
	box:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
	measure()
	return ropes
end

-- Fades a box's art with the rest of it (0 solid, 1 gone).
function Screen.fade(target: GuiObject, amount: number)
	if Screen.skin then
		Screen.skin.fade(target, amount)
	end
end

-- A hanging board with its title on a sign over the top beam.
function Screen.modal(parent: Instance, title: string, close: (() -> ())?, size: Vector2?): (Frame, Frame)
	local shade = Screen.frame(parent, {
		Name = "Modal",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		ZIndex = 50,
	})
	Screen.backdrop(shade, Theme.PanelDeep, 0.35)
	local dims = size or Vector2.new(570, 560)
	local framed = Screen.skin ~= nil
	local panel = Screen.panel(shade, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Slate,
		Active = true, -- sinks clicks so a toggle catcher under the panel only fires outside it
		ZIndex = 2,
		Skin = "board",
		SkinOptions = {},
	})
	Ui.make("UISizeConstraint", { MaxSize = dims, Parent = panel })
	panel.Size = UDim2.new(1, -24, 1, -24)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	local heading: GuiObject
	local words: TextLabel? = nil
	if framed then
		heading, words = Screen.sign(panel, title, { Position = UDim2.new(0.5, 0, 0, -14) })
		Screen.hang(panel, 56, 24)
	else
		heading = Screen.label(panel, title, {
			Font = Theme.Title,
			TextColor3 = Theme.Gold,
			MaxTextSize = 27,
			Position = UDim2.fromOffset(12, 10),
			Size = UDim2.new(1, if close then -78 else -24, 0, 44),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	if close then
		Screen.button(panel, "Close", close, {
			Cue = "ui_modal_close",
			Position = UDim2.new(1, if framed then -90 else -64, 0, if framed then 22 else 10),
			Size = UDim2.fromOffset(if framed then 74 else 54, 44),
			ZIndex = 4,
		})
	end
	local body =
		Screen.frame(panel, { Size = UDim2.new(1, -24, 1, -72), Position = UDim2.fromOffset(12, 60) })
	local function fitModal()
		local h = shade.AbsoluteSize.Y
		local density = math.clamp((h - 280) / 100, 0, 1)
		if words then
			-- Room for the beams, the posts and the sign above them.
			local cell = Screen.cell()
			local beam = 8 * cell
			local tall = if cell == 3 then 46 else 32
			local above = beam // 2 + tall // 2 + cell
			local margin = math.round(1 + density * 6)
			panel.Size = UDim2.new(1, -2 * beam - 20, 1, -beam - above - 2 * margin)
			panel.Position = UDim2.new(0.5, 0, 0.5, (above - beam) // 2)
			local wide = math.max(120, shade.AbsoluteSize.X - 2 * beam - 20)
			heading.Size =
				UDim2.fromOffset(math.min(wide - 40, 60 + #title * (if cell == 3 then 19 else 14)), tall)
			heading.Position = UDim2.new(0.5, 0, 0, -beam // 2)
			local limits = words:FindFirstChildOfClass("UITextSizeConstraint")
			if limits then
				limits.MaxTextSize = if cell == 3 then SIGN_TEXT else 19
			end
			local header = tall // 2 - beam // 2 + cell + math.round(4 + 6 * density)
			body.Position = UDim2.fromOffset(6 * cell, header)
			body.Size = UDim2.new(1, -12 * cell, 1, -header - 5 * cell)
			if seats[shade] then
				seats[shade]()
			end
			return
		end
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
