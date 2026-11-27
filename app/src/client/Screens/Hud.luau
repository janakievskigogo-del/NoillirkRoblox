--!strict

local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Toolbar = require(script.Parent.Toolbar)

local Hud = {}
local balloonColors = { Color3.fromHex("#83BDEA"), Theme.Gold, Color3.fromHex("#EE9FB7") }

local function readout(parent: Instance, caption: string, color: Color3)
	local panel = Screen.panel(parent, { BackgroundColor3 = Theme.Slate }, Theme.PromptEdge)
	Screen.label(panel, caption, {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 16),
		MaxTextSize = 12,
		TextColor3 = Theme.InkOnDark,
	})
	local digits = Screen.label(panel, "", {
		Position = UDim2.fromOffset(2, 17),
		Size = UDim2.new(1, -4, 0, 25),
		Font = Theme.Mono,
		MaxTextSize = 20,
		TextColor3 = color,
	})
	return panel, digits
end

function Hud.create(parent: Instance, pause: () -> (), toggleSound: () -> ())
	local root = Screen.frame(parent, { Name = "ClimbHud", Size = UDim2.fromScale(1, 1) })
	local pauseButton = Toolbar.control(root, "Pause", pause)
	local altitude, altitudeText = readout(root, "ALTITUDE", Theme.Gold)
	local score, scoreText = readout(root, "SCORE", Theme.Mint)
	local sound, setSound = Toolbar.sound(root, toggleSound)
	local progress = Screen.panel(
		root,
		{ Name = "Progress", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Theme.Slate },
		Theme.PromptEdge
	)
	local tierText = Screen.label(progress, "", {
		Position = UDim2.fromOffset(3, 0),
		Size = UDim2.new(1, -6, 0, 20),
		Font = Theme.Title,
		MaxTextSize = 15,
		TextColor3 = Theme.Gold,
	})
	local roundText = Screen.label(progress, "", {
		Position = UDim2.fromOffset(3, 19),
		Size = UDim2.new(1, -6, 0, 23),
		Font = Theme.Mono,
		MaxTextSize = 15,
	})
	local lives = Screen.row(progress, 24)
	lives.Position = UDim2.fromOffset(0, 18)
	local lifeIcons = {}
	for i, color in balloonColors do
		lifeIcons[i] = Toolbar.pixel(
			lives,
			{ "..###..", ".#####.", "#######", "#######", ".#####.", "..###..", "...#...", "....#.." },
			color,
			UDim2.new(0.5, (i - 2) * 24, 0.5, 0),
			2
		)
	end

	local lastMeters = -1
	return {
		root = root,
		sound = setSound,
		altitude = function(value: number)
			local meters = math.round(value)
			if meters ~= lastMeters then
				lastMeters = meters
				altitudeText.Text = Screen.format(meters) .. " m"
			end
		end,
		stats = function(points: number)
			scoreText.Text = Screen.format(points)
		end,
		progress = function(round: number, total: number, count: number, lastTier: string?)
			tierText.Text = if lastTier then string.upper(lastTier) else "CLIMB"
			local endless = total == 0
			roundText.Visible, lives.Visible = not endless, endless
			roundText.Text = `ROUND {round} / {total}`
			for i, icon in lifeIcons do
				icon.Visible = i <= count
			end
		end,
		layout = function(width: number, left: number, top: number, right: number): number
			local usable = width - left - right
			local twoRows = usable < 470
			local readoutWidth = math.clamp((usable - 112) / 2, 68, 116)
			pauseButton.Position = UDim2.fromOffset(left, top)
			altitude.Position, altitude.Size =
				UDim2.fromOffset(left + 49, top), UDim2.fromOffset(readoutWidth, 44)
			sound.Position = UDim2.new(1, -right - 44, 0, top)
			score.Position, score.Size =
				UDim2.new(1, -right - 49 - readoutWidth, 0, top), UDim2.fromOffset(readoutWidth, 44)
			progress.Position = UDim2.new(0.5, (left - right) / 2, 0, if twoRows then top + 50 else top)
			progress.Size = UDim2.fromOffset(138, 44)
			return top + (if twoRows then 94 else 44)
		end,
	}
end

return Hud
