--!strict
-- Noillirk loading screen (ReplicatedFirst). Covers the default Roblox one with the night sky above the Moon Gate and
-- the wooden LOADING bar. Client.Arrival takes over once the game is ready: it lifts the Cover and fills the bar as the
-- pet drops to the lobby. Everything is drawn natively, so nothing here waits for a download.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")

local GIVE_UP = 30 -- s: if the client never takes over, clear the screen instead of trapping the player
local WIDTH, HEIGHT = 590, 64 -- the bar at its design size, in 3 px blocks
local INK, NAVY = "#1c0e08", "#141e30"

local function box(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: string,
	layer: number?
): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.fromHex(color)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	frame.ZIndex = layer or 1
	frame.Parent = parent
	return frame
end

local gui = Instance.new("ScreenGui")
gui.Name = "NoillirkLoading"
gui.DisplayOrder = 50
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None
gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
gui.ClipToDeviceSafeArea = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Holds input until the lobby has arrived.
local shield = Instance.new("TextButton")
shield.Name = "Shield"
shield.Text = ""
shield.AutoButtonColor = false
shield.Selectable = false
shield.BackgroundTransparency = 1
shield.Size = UDim2.fromScale(1, 1)
shield.Parent = gui

local cover = Instance.new("CanvasGroup")
cover.Name = "Cover"
cover.BorderSizePixel = 0
cover.Interactable = false
cover.BackgroundColor3 = Color3.fromHex("#16192E")
cover.Size = UDim2.fromScale(1, 1)
cover.ZIndex = 2
-- The gradient gets its own frame: on the CanvasGroup it would tint the stars away too.
local night = box(cover, 0, 0, 0, 0, "#FFFFFF")
night.Name = "Night"
night.Size = UDim2.fromScale(1, 1)
local sky = Instance.new("UIGradient")
sky.Rotation = 90
sky.Color = ColorSequence.new(Color3.fromHex("#16192E"), Color3.fromHex("#262C50"))
sky.Parent = night
cover.Parent = gui
local random = Random.new(7)
for i = 1, 46 do
	local size = if i % 5 == 0 then 4 else 2
	local star = box(cover, 0, 0, size, size, "#E8ECFF", 2)
	star.Position = UDim2.fromScale(random:NextNumber(), random:NextNumber() * 0.86)
	star.BackgroundTransparency = random:NextNumber(0.2, 0.7)
end

local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.AnchorPoint = Vector2.new(0.5, 0.5)
bar.BackgroundTransparency = 1
bar.Size = UDim2.fromOffset(WIDTH, HEIGHT)
bar.Position = UDim2.fromScale(0.5, 0.887)
bar.ZIndex = 3
bar.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = bar

-- A stepped-corner plate, `inset` px inside the bar.
local function plate(inset: number, color: string)
	for step = 0, 2 do
		local x, y = inset + (2 - step) * 3, inset + step * 3
		box(bar, x, y, WIDTH - 2 * x, HEIGHT - 2 * y, color)
	end
end
plate(0, INK)
plate(3, "#d58736")
plate(6, "#9b5726")
box(bar, 9, HEIGHT - 12, WIDTH - 18, 3, "#733c1a")
plate(12, INK)
plate(15, NAVY)

-- The fill: 45 degree gold stripes in 3 px steps, clipped to the filled width, with a cream leading edge.
local INNER_W, INNER_H = WIDTH - 30, HEIGHT - 30
local track = box(bar, 15, 15, INNER_W, INNER_H, NAVY, 2)
track.Name = "Track"
track.BackgroundTransparency = 1
local fill = box(track, 0, 0, 0, INNER_H, "#f0ae33")
fill.Name = "Fill"
fill.ClipsDescendants = true
local stripes = box(fill, 0, 0, INNER_W + 72, INNER_H, "#f0ae33")
stripes.Name = "Stripes"
stripes.BackgroundTransparency = 1
for row = 0, math.ceil(INNER_H / 3) - 1 do
	for i = 0, math.ceil((INNER_W + 72) / 36) do
		box(stripes, i * 36 - row * 3, row * 3, 18, math.min(3, INNER_H - row * 3), "#ffd55a")
	end
end
local edge = box(fill, 0, 0, 4, INNER_H, "#fffbe3", 2)
edge.Name = "Edge"
edge.AnchorPoint = Vector2.new(1, 0)
edge.Position = UDim2.fromScale(1, 0)
local flash = box(track, 0, 0, INNER_W, INNER_H, "#fffbe9", 3)
flash.Name = "Flash"
flash.BackgroundTransparency = 1
for _, corner in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
	for _, step in { { 6, 0 }, { 3, 3 } } do
		box(
			track,
			if corner[1] == 0 then 0 else INNER_W - step[1],
			if corner[2] == 0 then step[2] else INNER_H - 3 - step[2],
			step[1],
			3,
			INK,
			4
		)
	end
end
-- Gold studs in the corners of the frame.
local STUD = { ".KKK.", "KhyyK", "KyyoK", "KyooK", ".KKK." }
local STUD_COLORS = { K = INK, h = "#fff0a0", y = "#ffd24d", o = "#d48a1c" }
for _, spot in { { 3, 3 }, { WIDTH - 18, 3 }, { 3, HEIGHT - 18 }, { WIDTH - 18, HEIGHT - 18 } } do
	for y, line in STUD do
		for x = 1, 5 do
			local color = STUD_COLORS[string.sub(line, x, x)]
			if color then
				box(bar, spot[1] + (x - 1) * 3, spot[2] + (y - 1) * 3, 3, 3, color, 5)
			end
		end
	end
end

local function text(name: string, value: string, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Arcade
	label.Text = value
	label.TextSize = 30
	label.TextColor3 = Color3.fromHex("#fff3dc")
	label.TextXAlignment = align
	label.Position = UDim2.fromOffset(32, 0)
	label.Size = UDim2.fromOffset(WIDTH - 60, HEIGHT)
	label.ZIndex = 6
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.fromHex("#14181e")
	outline.Thickness = 3
	outline.Parent = label
	label.Parent = bar
	return label
end
text("Loading", "LOADING", Enum.TextXAlignment.Left)
text("Percent", "0%", Enum.TextXAlignment.Right)

local function layout()
	local size = gui.AbsoluteSize
	if size.X > 0 then
		local fit = math.min(size.X / 1454, size.Y / 764)
		scale.Scale = math.min(math.clamp(fit, 0.62, 1.6), size.X * 0.92 / WIDTH)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
layout()
ReplicatedFirst:RemoveDefaultLoadingScreen()

task.delay(GIVE_UP, function()
	if gui.Parent and not gui:GetAttribute("Arriving") then
		warn("Noillirk: the game took too long to start, clearing the loading screen")
		gui:Destroy()
	end
end)
