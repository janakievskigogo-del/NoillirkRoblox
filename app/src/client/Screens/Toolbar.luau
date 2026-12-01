--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)

local patterns: { [string]: { string } } = {
	Sound = { "...#....", "..##.#..", "####..#.", "####.#..", "####..#.", "..##.#..", "...#...." },
	-- 9x9 cog: eight teeth around a hollow ring, so it still reads as a gear at 27px.
	Settings = {
		"..##.##..",
		"..#####..",
		".###.###.",
		"##.....##",
		"#...#...#",
		"##.....##",
		".###.###.",
		"..#####..",
		"..##.##..",
	},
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

function Toolbar.control(parent: Instance, name: string, action: () -> ()): TextButton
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
