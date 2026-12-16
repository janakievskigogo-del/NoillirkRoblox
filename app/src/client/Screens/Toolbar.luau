--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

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

local Toolbar = {}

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

-- Roblox's own topbar buttons (CoreGui TopBarApp): 44 px circles and pills filled #121215 at 0.08
-- transparency with no border, carrying 24 px #F7F7F8 icons. The Settings gear sits right beside them
-- and copies that look.
local NATIVE_FILL = Color3.fromHex("#121215")
local NATIVE_FILL_TRANSPARENCY = 0.08
local NATIVE_ICON = Color3.fromHex("#F7F7F8")

-- The Settings gear, one cell per pixel ("#" is drawn).
local GEAR_ROWS = {
	"..........###..........",
	"..........###..........",
	"....#.....###.....#....",
	"...###...#####...###...",
	"..###################..",
	"...#################...",
	"....###############....",
	"....###############....",
	"....#####.....#####....",
	"...#####.......#####...",
	"########.......########",
	"########.......########",
	"########.......########",
	"...#####.......#####...",
	"....#####.....#####....",
	"....###############....",
	"....###############....",
	"...#################...",
	"..###################..",
	"...###...#####...###...",
	"....#.....###.....#....",
	"..........###..........",
	"..........###..........",
}

local function drawGear(parent: GuiObject)
	local root = Screen.frame(parent, {
		Name = "Gear",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(#GEAR_ROWS[1], #GEAR_ROWS),
	})
	for y, row in GEAR_ROWS do
		local x = 1
		while x <= #row do
			local cell = row:sub(x, x)
			local nextX = x + 1
			while row:sub(nextX, nextX) == cell do
				nextX += 1
			end
			if cell == "#" then
				Screen.frame(root, {
					BackgroundColor3 = NATIVE_ICON,
					BackgroundTransparency = 0,
					Position = UDim2.fromOffset(x - 1, y - 1),
					Size = UDim2.fromOffset(nextX - x, 1),
				})
			end
			x = nextX
		end
	end
end

function Toolbar.control(parent: Instance, name: string, action: () -> ()): TextButton
	if name == "Settings" then
		-- Outlined = false gives the round 22 px corner and drops the ink border.
		local gear = Screen.button(parent, "", action, {
			Name = name,
			Size = UDim2.fromOffset(44, 44),
			BackgroundColor3 = NATIVE_FILL,
			BackgroundTransparency = NATIVE_FILL_TRANSPARENCY,
			Outlined = false,
		})
		drawGear(gear)
		return gear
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
