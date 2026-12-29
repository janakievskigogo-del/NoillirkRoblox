--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local UserInputService = game:GetService("UserInputService")
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local patterns: { [string]: { string } } = {
	Sound = { "...#....", "..##.#..", "####..#.", "####.#..", "####..#.", "..##.#..", "...#...." },
	Help = { ".####.", "##..##", "....##", "..###.", "..##..", "......", "..##.." },
	Limited = { "...#...", "...#...", "..###..", "#######", ".#####.", ".##.##.", ".#...#." },
	Trade = { "....#..", "######.", "....#..", "..#....", ".######", "..#...." },
	Inventory = { ".#####.", "#######", "#..#..#", "#######", "#.....#", "#######" },
	Leaderboard = { "###.###", "#.###.#", ".#####.", "..###..", "...#...", ".#####." },
	Pause = { "#######", ".......", "#######", ".......", "#######" },
	Feather = { ".....##", "....###", "...###.", "..###..", ".###...", ".#.....", "#......" },
	Balloon = { "..###..", ".#####.", "#######", "#######", ".#####.", "..###..", "...#...", "....#.." },
}

-- Two-tone icons for signs and buttons: "w" is the main colour, "o" the second.
local ICONS: { [string]: { string } } = {
	peak = {
		".....w.....",
		"....www....",
		"....wow....",
		"...woooww..",
		"..woooooow.",
		"..ooooooooo",
		".oooooooooo",
		"ooooooooooo",
	},
	star = {
		"....w....",
		"...www...",
		"...www...",
		"wwwwwwwww",
		".wwwwwww.",
		"..wwwww..",
		"..wwwww..",
		".www.www.",
		".w.....w.",
	},
	bolt = { "...www", "..www.", ".www..", "wwwwww", "...ww.", "..ww..", ".ww...", ".w...." },
	up = { "....w....", "...www...", "..wwwww..", ".wwwwwww.", "...www...", "...www...", "...www..." },
	next = { "w....", "www..", "wwww.", "wwwww", "wwww.", "www..", "w...." },
	back = { "....w", "..www", ".wwww", "wwwww", ".wwww", "..www", "....w" },
	help = { ".wwww.", "ww..ww", "....ww", "..www.", "..ww..", "......", "..ww..", "..ww.." },
	gear = {
		".w.www.w.",
		"wwwwwwwww",
		".wwwwwww.",
		"www...www",
		"www...www",
		"www...www",
		".wwwwwww.",
		"wwwwwwwww",
		".w.www.w.",
	},
	door = { "wwwwww...", "w....w...", "w...w.w..", "w.wwwwww.", "w...w.w..", "w....w...", "wwwwww..." },
	skip = { "w...w..w", "www.wwww", "wwwwwwww", "wwwwwwww", "www.wwww", "w...w..w" },
	flag = { "wwwwww..", "wwwwwww.", "wwwwwwww", "wwwwwww.", "wwwwww..", "ww......", "ww......", "ww......" },
	again = {
		"..wwww.w",
		".ww..www",
		"ww...www",
		"ww......",
		"ww....ww",
		".ww..ww.",
		"..wwww..",
	},
	share = {
		"....ww..",
		"....www.",
		".wwwwwww",
		"wwwwwwww",
		"ww..www.",
		"ww..ww..",
		"ww......",
	},
	home = {
		"....w....",
		"...www...",
		"..wwwww..",
		".wwwwwww.",
		"wwwwwwwww",
		".www.www.",
		".ww...ww.",
		".ww...ww.",
	},
	feather = {
		"......ww",
		"....wwwo",
		"...wwoww",
		"..wwoww.",
		".wwoww..",
		".woww...",
		".oww....",
		"o.......",
	},
	people = { ".ww...oo.", ".ww...oo.", ".........", "wwww.oooo", "wwww.oooo", "wwww.oooo" },
	cloud = { "...www...", "..wwwwww.", ".wwwwwwww", "wwwwwwwww", ".wwwwwww." },
	plus = { "..ww..", "..ww..", "wwwwww", "wwwwww", "..ww..", "..ww.." },
}

local Toolbar = {}

function Toolbar.icon(
	parent: Instance,
	name: string,
	position: UDim2,
	scale: number,
	main: Color3,
	second: Color3?
): Frame
	local rows = ICONS[name]
	local root = Screen.frame(parent, {
		Name = "Glyph",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(#rows[1] * scale, #rows * scale),
		Interactable = false,
	})
	for y, row in rows do
		local x = 1
		while x <= #row do
			local cell = row:sub(x, x)
			local stop = x
			while row:sub(stop + 1, stop + 1) == cell do
				stop += 1
			end
			if cell ~= "." then
				Screen.frame(root, {
					Name = if cell == "w" then "Main" else "Second",
					BackgroundColor3 = if cell == "w" then main else second or main,
					BackgroundTransparency = 0,
					Position = UDim2.fromOffset((x - 1) * scale, (y - 1) * scale),
					Size = UDim2.fromOffset((stop - x + 1) * scale, scale),
				})
			end
			x = stop + 1
		end
	end
	return root
end

-- An icon just before a text button's words, in their colour; the pair sits in the middle of the button.
function Toolbar.mark(button: TextButton, name: string, scale: number?)
	local inset = button:FindFirstChild("FrameInset")
	if not inset or not inset:IsA("UIPadding") then
		return
	end
	local unit = scale or math.max(2, Screen.cell())
	local wide = #ICONS[name][1] * unit
	local glyph = Toolbar.icon(button, name, UDim2.fromScale(0.5, 0.5), unit, button.TextColor3)
	inset.PaddingLeft = UDim.new(0, 9 + wide + 9)
	local function follow()
		glyph.Position = UDim2.new(0.5, -math.round(button.TextBounds.X / 2) - 9 - wide // 2, 0.5, 0)
	end
	button:GetPropertyChangedSignal("TextBounds"):Connect(follow)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow)
	follow()
	button:GetPropertyChangedSignal("TextColor3"):Connect(function()
		for _, pixel in glyph:GetChildren() do
			if pixel:IsA("Frame") then
				pixel.BackgroundColor3 = button.TextColor3
			end
		end
	end)
end

function Toolbar.pixel(
	parent: Instance,
	rows: { string },
	color: Color3,
	position: UDim2,
	scale: number?
): Frame
	local unit = scale or 3
	local root = Screen.frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(#rows[1] * unit, #rows * unit),
	})
	for y, row in rows do
		for x = 1, #row do
			if row:sub(x, x) == "#" then
				Screen.frame(root, {
					BackgroundColor3 = color,
					BackgroundTransparency = 0,
					Position = UDim2.fromOffset((x - 1) * unit, (y - 1) * unit),
					Size = UDim2.fromOffset(unit, unit),
				})
			end
		end
	end
	return root
end

function Toolbar.symbol(parent: Instance, name: string, color: Color3, position: UDim2): Frame
	return Toolbar.pixel(parent, patterns[name], color, position)
end

-- The Settings gear continues Roblox's own row of top buttons (CoreGui TopBarApp): a 44 px circle filled #121215 at
-- 0.08 transparency with no border. It carries a pixel gear, 2 px per cell.
local NATIVE_FILL = Color3.fromHex("#121215")
local NATIVE_OPEN = Color3.fromHex("#3C3F4A")
local GEAR = {
	".....hhh.....",
	"..h..hhh..h..",
	".hhhhhhhhhhh.",
	"..hhhhhhhhh..",
	"..hhhhhhhhh..",
	"hhhhh...hhhhh",
	"ggggg...ggggg",
	"ggggg...ggggg",
	"..ggggggggg..",
	"..ggggggggg..",
	".ggggggggggg.",
	"..g..ggg..g..",
	".....ddd.....",
}
local GEAR_INKS = {
	h = Color3.fromHex("#C9DCF2"),
	g = Color3.fromHex("#8FB0D6"),
	d = Color3.fromHex("#6689B5"),
}

local gearButton: TextButton? = nil
local gearHint: Frame? = nil

local function makeGear(parent: Instance, action: () -> ()): TextButton
	local gear = Screen.button(parent, "", action, {
		Name = "Settings",
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = NATIVE_FILL,
		BackgroundTransparency = 0.08,
		Outlined = false,
		Skin = false,
	})
	local root = Screen.frame(gear, {
		Name = "Gear",
		Position = UDim2.fromOffset(9, 9),
		Size = UDim2.fromOffset(26, 26),
	})
	for y, row in GEAR do
		local x = 1
		while x <= #row do
			local cell, stop = row:sub(x, x), x
			while row:sub(stop + 1, stop + 1) == cell do
				stop += 1
			end
			if cell ~= "." then
				Screen.frame(root, {
					BackgroundColor3 = GEAR_INKS[cell],
					BackgroundTransparency = 0,
					Position = UDim2.fromOffset((x - 1) * 2, (y - 1) * 2),
					Size = UDim2.fromOffset((stop - x + 1) * 2, 2),
				})
			end
			x = stop + 1
		end
	end
	-- Its name, under a resting mouse.
	local hint = Screen.frame(gear, {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 6),
		Size = UDim2.fromOffset(94, 27),
		BackgroundColor3 = NATIVE_FILL,
		BackgroundTransparency = 0.08,
		Visible = false,
	})
	Ui.corner(14).Parent = hint
	Screen.label(hint, "SETTINGS", {
		Font = Enum.Font.BuilderSansExtraBold,
		TextColor3 = Color3.fromHex("#F7F7F8"),
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		MaxTextSize = 14,
	})
	gear.MouseEnter:Connect(function()
		hint.Visible = UserInputService.MouseEnabled and not UserInputService.TouchEnabled
	end)
	gear.MouseLeave:Connect(function()
		hint.Visible = false
	end)
	gearButton, gearHint = gear, hint
	return gear
end

-- The gear's circle is lighter while its window is open.
function Toolbar.settingsOpen(on: boolean)
	if gearButton and gearHint then
		Screen.buttonColors(gearButton, if on then NATIVE_OPEN else NATIVE_FILL, Color3.new(1, 1, 1))
		gearHint.Visible = false
	end
end

function Toolbar.control(parent: Instance, name: string, action: () -> ()): TextButton
	if name == "Settings" then
		return makeGear(parent, action)
	end
	local button = Screen.button(parent, "", action, {
		Name = name,
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Theme.Slate,
	})
	Toolbar.symbol(button, name, Theme.InkOnDark, UDim2.fromScale(0.5, 0.5))
	return button
end

function Toolbar.sound(parent: Instance, action: () -> ())
	local button = Toolbar.control(parent, "Sound", action)
	local slash = Toolbar.pixel(
		button,
		{ "#......", ".#.....", "..#....", "...#...", "....#..", ".....#.", "......#" },
		Theme.Coral,
		UDim2.fromScale(0.5, 0.5),
		4
	)
	return button,
		function(enabled: boolean)
			slash.Visible = not enabled
			button.Name = if enabled then "MuteSound" else "EnableSound"
		end
end

return Toolbar
