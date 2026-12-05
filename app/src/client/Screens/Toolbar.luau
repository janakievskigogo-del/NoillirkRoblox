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

local GEAR_ROWS = {
	"...........xxx...........",
	"..........x###x..........",
	".....x....x###x....x.....",
	"....x#x...x###x...x#x....",
	"...x###xxx#####xxx###x...",
	"..x###################x..",
	"...x#################x...",
	"....x###############x....",
	"....x###############x....",
	"....x#####xxxxx#####x....",
	".xxx#####x.....x#####xxx.",
	"x########x.....x########x",
	"x########x.....x########x",
	"x########x.....x########x",
	".xxx#####x.....x#####xxx.",
	"....x#####xxxxx#####x....",
	"....x###############x....",
	"....x###############x....",
	"...x#################x...",
	"..x###################x..",
	"...x###xxx#####xxx###x...",
	"....x#x...x###x...x#x....",
	".....x....x###x....x.....",
	"..........x###x..........",
	"...........xxx...........",
}
local GEAR_COLORS = {
	["#"] = Color3.fromHex("#E6EAF2"),
	x = Color3.fromHex("#080B12"),
}

local function drawGear(parent: GuiObject)
	local root = Screen.frame(parent, {
		Name = "Gear",
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(25, 25),
	})
	for y, row in GEAR_ROWS do
		local x = 1
		while x <= #row do
			local cell = row:sub(x, x)
			local nextX = x + 1
			while row:sub(nextX, nextX) == cell do
				nextX += 1
			end
			local color = GEAR_COLORS[cell]
			if color then
				Screen.frame(root, {
					BackgroundColor3 = color,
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
	local button = Screen.button(parent, "", action, {
		Name = name,
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Theme.Slate,
	})
	if name == "Settings" then
		drawGear(button)
	else
		Toolbar.symbol(button, name, Theme.InkOnDark, UDim2.fromScale(0.5, 0.5))
	end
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
