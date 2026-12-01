--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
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
	if name == "Settings" then
		Toolbar.gear(button)
	else
		Toolbar.symbol(button, name, Theme.InkOnDark, UDim2.fromScale(0.5, 0.5))
	end
	return button
end

-- Crisp vector cog: eight symmetric rounded teeth under a light ring with a hollow centre, each edge
-- traced by a thin dark stroke so it reads cleanly on the navy button at any DPI.
function Toolbar.gear(parent: GuiObject): Frame
	local fill, edge = Color3.fromHex("#E6EAF2"), Color3.fromHex("#0F172A")
	local root = Screen.frame(parent, {
		Name = "Gear",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
	})
	local function disc(size: number, color: Color3, z: number): Frame
		local frame = Screen.frame(root, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 0,
			BackgroundColor3 = color,
			ZIndex = z,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
		Ui.make("UIStroke", { Color = edge, Thickness = 1, Transparency = 0.25, Parent = frame })
		return frame
	end
	for i = 0, 7 do
		local angle = math.rad(i * 45)
		local tooth = Screen.frame(root, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.sin(angle) * 11, 0.5, -math.cos(angle) * 11),
			Size = UDim2.fromOffset(7, 8),
			Rotation = i * 45,
			BackgroundTransparency = 0,
			BackgroundColor3 = fill,
			ZIndex = 1,
		})
		Ui.make("UICorner", { CornerRadius = UDim.new(0, 2), Parent = tooth })
		Ui.make("UIStroke", { Color = edge, Thickness = 1, Transparency = 0.25, Parent = tooth })
	end
	disc(20, fill, 2)
	disc(8, Theme.Slate, 3)
	return root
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
