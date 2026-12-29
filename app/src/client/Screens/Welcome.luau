--!strict
-- The welcome board a brand-new player meets once: it drops into the lobby on its ropes, greets them by display name
-- and offers one button. Drawn from WelcomeArt on whole-pixel cells, so its edges stay crisp at every screen size.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)
local WelcomeArt = require(script.Parent.WelcomeArt)

local Welcome = {}

local BOARD, BUTTON = WelcomeArt.board, WelcomeArt.button
local TOP = 58 -- cells from the design's top edge to the board
local BUTTON_X, BUTTON_Y = 53, 78 -- the button overlaps the board's bottom rails
local SEAT = 7 -- the row of the top beam the pet's paws rest on
local ROPES = { 59, 171 }
local CENTER = 118.5 -- the lantern hangs off the left, so the panel's middle is right of the art's middle
local OUT = 0.35 -- s for the board to leave

local palette: { Color3 } = {}
for i, hex in WelcomeArt.palette do
	palette[i] = Color3.fromHex(hex)
end

type Block = { frame: Frame, x: number, y: number, w: number, h: number }
local function blocks(parent: Instance, art: { rects: string }): { Block }
	local list = {}
	for x, y, w, h, color in string.gmatch(art.rects, "(%d+),(%d+),(%d+),(%d+),(%d+)") do
		local frame = Instance.new("Frame")
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = palette[tonumber(color) :: number]
		table.insert(list, {
			frame = frame,
			x = tonumber(x) :: number,
			y = tonumber(y) :: number,
			w = tonumber(w) :: number,
			h = tonumber(h) :: number,
		})
	end
	for _, block in list do
		block.frame.Parent = parent
	end
	return list
end

-- One rope strand column: the twist repeats every 5 rows, so 3 repeats fit in one hard-stepped gradient.
local ROPE_DARK, ROPE_MID, ROPE_LIGHT =
	Color3.fromHex("#5e3716"), Color3.fromHex("#a86c2b"), Color3.fromHex("#cf9545")
local ROPE_ROWS, ROPE_PIECES = 15, 8
local function strand(column: number): ColorSequence
	local function shade(row: number): Color3
		local s = (column + row) % 5
		return if s == 0 then ROPE_DARK elseif s < 3 then ROPE_MID else ROPE_LIGHT
	end
	local points = { ColorSequenceKeypoint.new(0, shade(0)) }
	for row = 1, ROPE_ROWS - 1 do
		if shade(row) ~= shade(row - 1) and #points <= 17 then
			table.insert(points, ColorSequenceKeypoint.new(row / ROPE_ROWS - 0.001, shade(row - 1)))
			table.insert(points, ColorSequenceKeypoint.new(row / ROPE_ROWS, shade(row)))
		end
	end
	table.insert(points, ColorSequenceKeypoint.new(1, points[#points].Value))
	return ColorSequence.new(points)
end

-- Damped drop: falls in, overshoots a little and settles.
local function drop(t: number): number
	local u = math.clamp(t, 0, 1)
	return if u >= 1 then 1 else 1 - math.exp(-5.5 * u) * math.cos(9 * u)
end
local function pop(t: number): number
	local u = math.clamp(t, 0, 1) - 1
	return 1 + 2.4 * u * u * u + 1.4 * u * u
end

function Welcome.create(
	playerGui: PlayerGui,
	name: string,
	begin: () -> ()
): {
	gui: ScreenGui,
	seat: () -> (number, number, number),
	destroy: () -> (),
}
	local gui: ScreenGui = Ui.make("ScreenGui", {
		Name = "NoillirkWelcome",
		DisplayOrder = 8, -- over the lobby, menus and the Settings gear
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	-- Dims the lobby and holds input behind the board; darkest at the sides, like lamplight in the middle.
	local shade: TextButton = Ui.make("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#070B14"),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	Ui.make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.32),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = shade,
	})
	local panel = Screen.frame(gui, { Name = "Board", ZIndex = 2 })
	local ropes: { Frame } = {}
	for _ = 1, 2 do
		local rope = Screen.frame(panel, {
			Name = "Rope",
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromHex("#24140B"),
			AnchorPoint = Vector2.new(0, 1),
		})
		for piece = 1, ROPE_PIECES do
			for column = 1, 5 do
				local line = Screen.frame(rope, {
					BackgroundTransparency = 0,
					BackgroundColor3 = Color3.new(1, 1, 1),
					Position = UDim2.fromScale(column / 7, (piece - 1) / ROPE_PIECES),
					Size = UDim2.fromScale(1 / 7, 1 / ROPE_PIECES),
				})
				Ui.make("UIGradient", { Rotation = 90, Color = strand(column), Parent = line })
			end
		end
		table.insert(ropes, rope)
	end
	local face = Screen.frame(panel, { Name = "Art", ZIndex = 2 })
	local boardBlocks = blocks(face, BOARD)
	local function words(parent: Instance, text: string, props: { [string]: any }): TextLabel
		local label = Ui.make("TextLabel", {
			BackgroundTransparency = 1,
			Font = Theme.Title,
			Text = text,
			ZIndex = 3,
			Parent = parent,
		})
		for key, value in props do
			label[key] = value
		end
		return label
	end
	local function outline(label: TextLabel): UIStroke
		return Ui.make("UIStroke", { Color = Theme.Slate, Parent = label })
	end
	local title =
		words(panel, "WELCOME TO NOILLIRK", { Name = "Title", TextColor3 = Color3.fromHex("#FFF3DC") })
	local titleOutline = outline(title)
	type Letter = { label: TextLabel, outline: UIStroke, scale: UIScale, x: number }
	local letters: { Letter } = {}
	for first, last in utf8.graphemes(name) do
		local label = words(panel, string.sub(name, first, last), {
			Name = "Letter",
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextColor3 = Color3.fromHex("#FFD24D"),
			TextTransparency = 1,
		})
		table.insert(letters, {
			label = label,
			outline = outline(label),
			scale = Ui.make("UIScale", { Parent = label }),
			x = 0,
		})
	end

	local button: TextButton = Ui.make("TextButton", {
		Name = "StartTutorial",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		ZIndex = 4,
		Parent = panel,
	})
	-- Small boards draw a thin button: fingers get at least 44 px.
	local reach: TextButton = Ui.make("TextButton", {
		Name = "Reach",
		Text = "",
		BackgroundTransparency = 1,
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = button,
	})
	local buttonArt = Screen.frame(button, { Name = "Art", Size = UDim2.fromScale(1, 1) })
	local buttonBlocks = blocks(buttonArt, BUTTON)
	local buttonScale = Ui.make("UIScale", { Parent = button })
	local caption = words(button, "START TUTORIAL", {
		Name = "Caption",
		Font = Enum.Font.BuilderSansExtraBold,
		TextColor3 = Color3.fromHex("#FFF7EA"),
		ZIndex = 3,
	})
	local captionShadow = words(button, "START TUTORIAL", {
		Name = "Shadow",
		Font = Enum.Font.BuilderSansExtraBold,
		TextColor3 = Color3.fromHex("#7D0F36"),
		ZIndex = 2,
	})

	local cell, boardX, boardY, height = 4, 0, 0, 764
	local function place(list: { Block })
		for _, block in list do
			block.frame.Position = UDim2.fromOffset(block.x * cell, block.y * cell)
			block.frame.Size = UDim2.fromOffset(block.w * cell, block.h * cell)
		end
	end
	local function layout()
		local size = gui.AbsoluteSize
		if size.X <= 0 then
			return
		end
		height = size.Y
		-- Whole pixels per cell, never wider than the screen; small phones round up so the button stays touchable.
		cell = math.max(
			1,
			math.min(
				math.floor(math.min(size.X / 1454, size.Y / 764) * 4 + 0.5),
				math.floor(size.X * 0.96 / BOARD.width)
			)
		)
		boardX = math.floor(size.X / 2 - CENTER * cell + 0.5)
		boardY = math.floor(math.min(TOP * cell, size.Y - (BOARD.height + 8) * cell - 8))
		panel.Size = UDim2.fromOffset(BOARD.width * cell, BOARD.height * cell)
		face.Size = panel.Size
		place(boardBlocks)
		place(buttonBlocks)
		for i, rope in ropes do
			rope.Position = UDim2.fromOffset(ROPES[i] * cell, 4 * cell)
			rope.Size = UDim2.fromOffset(7 * cell, ROPE_ROWS * ROPE_PIECES * cell)
		end
		local thick = math.max(1, 0.75 * cell)
		title.Position = UDim2.fromOffset(28 * cell, 21 * cell)
		title.Size = UDim2.fromOffset(181 * cell, 13 * cell)
		title.TextSize = 10 * cell
		titleOutline.Thickness = thick
		-- The name fills the board but never touches its frame, whatever its length.
		local textSize = math.min(24 * cell, 100)
		local room = 158 * cell
		local function measure(at: number): (number, { number })
			local total, widths = 0, {}
			for i, letter in letters do
				local wide =
					TextService:GetTextSize(letter.label.Text, at, Theme.Title, Vector2.new(1e4, 1e4)).X
				widths[i] = wide
				total += wide
			end
			return total, widths
		end
		local total, widths = measure(textSize)
		if total > room then
			textSize = math.max(8, math.floor(textSize * room / total))
			total, widths = measure(textSize)
		end
		local x = CENTER * cell - total / 2
		for i, letter in letters do
			letter.x = x + widths[i] / 2
			letter.label.Size = UDim2.fromOffset(widths[i] + 4, textSize * 1.3)
			letter.label.TextSize = textSize
			letter.outline.Thickness = thick
			x += widths[i]
		end
		button.Size = UDim2.fromOffset(BUTTON.width * cell, BUTTON.height * cell)
		button.Position =
			UDim2.fromOffset((BUTTON_X + BUTTON.width / 2) * cell, (BUTTON_Y + BUTTON.height / 2) * cell)
		reach.Size = UDim2.new(1, 0, 0, math.max(44, BUTTON.height * cell))
		caption.TextSize, captionShadow.TextSize = math.min(100, 11.5 * cell), math.min(100, 11.5 * cell)
		caption.Size = UDim2.new(1, 0, 1, -2 * cell)
		captionShadow.Size = caption.Size
		captionShadow.Position = UDim2.fromOffset(0, cell)
	end

	local age, leaving = 0, nil :: number?
	local lift = 1
	local typed = 1.05 + #letters * 0.045 + 0.15 -- s when the whole name has landed
	local function update(dt: number)
		age += math.min(dt, 1 / 20)
		local still = Screen.reduceMotion or GuiService.ReducedMotionEnabled
		local out = if leaving then math.clamp((age - leaving) / OUT, 0, 1) else 0
		shade.BackgroundTransparency = 1
			- 0.8 * (if still then 1 else 1 - (1 - math.clamp(age / 0.35, 0, 1)) ^ 3) * (1 - out)
		lift = (if still then 0 else 1 - drop((age - 0.1) / 0.95)) + out * out
		panel.Position = UDim2.fromOffset(boardX, boardY - math.floor(lift * (height * 0.84) + 0.5))
		for i, letter in letters do
			local u = if still then 1 else (age - 1.05 - (i - 1) * 0.045) / 0.22
			local alpha = math.clamp(u * 3, 0, 1)
			letter.label.TextTransparency = 1 - alpha
			letter.outline.Transparency = 1 - alpha
			letter.scale.Scale = 2.1 + (1 - 2.1) * pop(u)
			local wave = if still or u <= 1 then 0 else math.sin(age * 3 - i * 0.45) * 0.6 * cell
			letter.label.Position = UDim2.fromOffset(letter.x, 52 * cell + wave)
		end
		local shown = if still then 1 else (age - typed - 0.25) / 0.35
		if shown > 0 and not button.Visible then
			button.Visible = true
			if GuiService:IsTenFootInterface() or game:GetService("UserInputService").GamepadEnabled then
				GuiService.SelectedObject = button
			end
		end
		buttonScale.Scale = if shown < 1 then math.max(0.01, pop(shown)) else 1
	end

	local connection: RBXScriptConnection
	local resized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout()
		update(0)
	end)
	local function destroy()
		connection:Disconnect()
		resized:Disconnect()
		if GuiService.SelectedObject == button then
			GuiService.SelectedObject = nil
		end
		gui:Destroy()
	end
	button.MouseEnter:Connect(function()
		buttonArt.Position = UDim2.fromOffset(0, -1)
	end)
	button.MouseLeave:Connect(function()
		buttonArt.Position = UDim2.new()
	end)
	local function press()
		if leaving then
			return
		end
		leaving = age
		Sounds.play("ui_primary_btn")
		task.delay(OUT, begin)
	end
	button.Activated:Connect(press)
	reach.Activated:Connect(press)
	gui.Parent = playerGui
	layout()
	update(0)
	connection = RunService.RenderStepped:Connect(update)
	return {
		gui = gui,
		-- Where the pet sits: x from the screen centre, the y its paws rest on, and its standing height, in px.
		seat = function(): (number, number, number)
			return 37 * cell - cell * 0.5, boardY + SEAT * cell, 64 * cell
		end,
		destroy = destroy,
	}
end

return Welcome
