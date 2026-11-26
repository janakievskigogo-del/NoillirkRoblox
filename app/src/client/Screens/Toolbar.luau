--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Landmarks = require(Shared.Landmarks)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)

local PADDING = 4
local WIDTH = Theme.MinTouch * 4 + PADDING * 2
local HEIGHT = Theme.MinTouch + PADDING * 2
local PIXEL = 2
local ICONS = {
	Speaker = {
		".....#....",
		"....##.#..",
		"...###..#.",
		"#####.#..#",
		"#####..#.#",
		"#####..#.#",
		"#####.#..#",
		"...###..#.",
		"....##.#..",
		".....#....",
	},
	Music = {
		"....#####.",
		"....#####.",
		"....#...#.",
		"....#...#.",
		"....#...#.",
		"....#...#.",
		"....#.###.",
		"..###.###.",
		".####.....",
		"..##......",
	},
	Report = {
		".##.......",
		".##.####..",
		".#######..",
		".########.",
		".######...",
		".##.......",
		".##.......",
		".##.......",
		".##.......",
		".##.......",
	},
	Exit = {
		".########.",
		".##....##.",
		".###...##.",
		".####..##.",
		".##.##.##.",
		".##.##.##.",
		".####..##.",
		".###...##.",
		".##....##.",
		".##.#####.",
	},
}

local function pixel(parent: GuiObject, x: number, y: number, color: Color3): Frame
	return Screen.frame(parent, {
		Position = UDim2.fromOffset(x * PIXEL, y * PIXEL),
		Size = UDim2.fromOffset(PIXEL, PIXEL),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
	})
end

local function icon(parent: GuiButton, rows: { string })
	local art = Screen.frame(parent, {
		Name = "PixelIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
	})
	local pixels = {}
	for y, row in rows do
		for x = 1, #row do
			if row:sub(x, x) == "#" then
				table.insert(pixels, pixel(art, x - 1, y - 1, Theme.InkOnDark))
			end
		end
	end
	return art, pixels
end

local Toolbar = {}

function Toolbar.create(parent: Instance, goHome: () -> (), report: () -> ())
	local root = Screen.frame(parent, {
		Name = "Toolbar",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.PanelDeep,
		ZIndex = 2,
	})
	Ui.corner(HEIGHT / 2).Parent = root
	Ui.stroke(Theme.PromptEdge, 1).Parent = root

	local callout = Screen.frame(root, {
		Name = "NextLandmark",
		Position = UDim2.fromOffset(0, HEIGHT + 7),
		Size = UDim2.fromOffset(WIDTH, 27),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.PromptFill,
	})
	Ui.corner(6).Parent = callout
	Ui.stroke(Theme.PromptEdge, 1).Parent = callout
	local landmarkLabel = Screen.label(callout, "", {
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -12, 1, 0),
		MaxTextSize = 14,
	})

	local tooltip = Screen.frame(root, {
		Name = "Tooltip",
		Visible = false,
		Position = UDim2.fromOffset(0, HEIGHT + 39),
		Size = UDim2.fromOffset(WIDTH, 27),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Panel,
		ZIndex = 2,
	})
	Ui.corner(6).Parent = tooltip
	Ui.stroke(Theme.PromptEdge, 1).Parent = tooltip
	local tooltipText = Screen.label(tooltip, "", {
		Size = UDim2.fromScale(1, 1),
		MaxTextSize = 13,
		ZIndex = 2,
	})
	local activeTooltip: TextButton? = nil

	local function hideTooltip()
		activeTooltip = nil
		tooltip.Visible = false
	end

	local function control(
		index: number,
		name: string,
		rows: { string },
		description: () -> string,
		action: () -> (),
		enabled: (() -> boolean)?
	)
		local updateState: () -> ()
		local button = Screen.button(root, "", function()
			action()
			updateState()
		end, {
			Name = name,
			Position = UDim2.fromOffset(PADDING + (index - 1) * Theme.MinTouch, PADDING),
			Size = UDim2.fromOffset(Theme.MinTouch, Theme.MinTouch),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = 1,
			Outlined = false,
		})
		local art, pixels = icon(button, rows)
		local slash: Frame? = nil
		if enabled then
			local slashArt = Screen.frame(art, { Name = "Slash", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
			for i = 0, 9 do
				pixel(slashArt, i, i, Theme.Coral)
				if i < 9 then
					pixel(slashArt, i + 1, i, Theme.Coral)
				end
			end
			slash = slashArt
		end
		updateState = function()
			if enabled and slash then
				local on = enabled()
				slash.Visible = not on
				for _, part in pixels do
					part.BackgroundTransparency = if on then 0 else 0.55
				end
			end
			if activeTooltip == button then
				tooltipText.Text = description()
			end
		end
		updateState()
		local function showTooltip()
			activeTooltip = button
			tooltipText.Text = description()
			tooltip.Visible = true
		end
		local function clearTooltip()
			if activeTooltip == button then
				hideTooltip()
			end
		end
		button.MouseEnter:Connect(showTooltip)
		button.MouseLeave:Connect(clearTooltip)
		button.SelectionGained:Connect(showTooltip)
		button.SelectionLost:Connect(clearTooltip)
	end

	control(1, "SoundEffects", ICONS.Speaker, function()
		return if Sounds.enabled then "Mute sound effects" else "Enable sound effects"
	end, function()
		Sounds.enabled = not Sounds.enabled
	end, function()
		return Sounds.enabled
	end)
	control(
		2,
		"Music",
		ICONS.Music,
		function()
			return if Sounds.musicEnabled then "Mute music" else "Enable music"
		end,
		Sounds.toggleMusic,
		function()
			return Sounds.musicEnabled
		end
	)
	control(3, "ReportPrompt", ICONS.Report, function()
		return "Report prompt"
	end, report)
	control(4, "ExitToHome", ICONS.Exit, function()
		return "Exit to Home"
	end, goHome)

	local lastIndex = 0
	return {
		layout = function(right: number, top: number): number
			root.Position = UDim2.new(1, -right, 0, top)
			return top + HEIGHT + 7 + 27
		end,
		altitude = function(meters: number)
			local index = 1
			while index <= #Landmarks and Landmarks[index].height <= meters do
				index += 1
			end
			if index == lastIndex then
				return
			end
			lastIndex = index
			local nextLandmark = Landmarks[index]
			callout.Visible = nextLandmark ~= nil
			if nextLandmark then
				landmarkLabel.Text = nextLandmark.name .. " " .. Screen.format(nextLandmark.height) .. "m"
			end
		end,
		hideTooltip = hideTooltip,
	}
end

return Toolbar
