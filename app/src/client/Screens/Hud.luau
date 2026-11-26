--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Toolbar = require(script.Parent.Toolbar)

local Hud = {}

function Hud.create(parent: Instance, goHome: () -> (), report: () -> ())
	local root = Screen.frame(parent, { Name = "HUD", Size = UDim2.fromScale(1, 1) })
	local stats = Screen.panel(root, { Name = "Stats", Size = UDim2.fromOffset(175, 76) })
	local altitude = Screen.label(stats, "0m", {
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Gold,
		Font = Theme.Mono,
		MaxTextSize = 22,
		Position = UDim2.fromOffset(8, 3),
		Size = UDim2.new(1, -16, 0, 25),
	})
	local points = Screen.label(stats, "0 pts", {
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Mono,
		MaxTextSize = 15,
		Position = UDim2.fromOffset(8, 28),
		Size = UDim2.new(1, -16, 0, 20),
	})
	local best = Screen.label(stats, "Best 0m", {
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.MutedOnDark,
		Font = Theme.Mono,
		MaxTextSize = 13,
		Position = UDim2.fromOffset(8, 50),
		Size = UDim2.new(1, -16, 0, 20),
	})
	local toolbar = Toolbar.create(root, goHome, report)
	local progress = Screen.panel(
		root,
		{ Name = "Progress", Size = UDim2.fromOffset(200, 47), AnchorPoint = Vector2.new(0.5, 0) }
	)
	local count = Screen.label(progress, "Q 1/10", {
		Font = Theme.Mono,
		TextColor3 = Theme.Gold,
		MaxTextSize = 16,
		Size = UDim2.new(1, -16, 0, 23),
		Position = UDim2.fromOffset(8, 2),
	})
	local strip =
		Screen.frame(progress, { Size = UDim2.new(1, -14, 0, 7), Position = UDim2.fromOffset(7, 31) })
	local segments: { GuiObject } = {}
	for i = 1, 20 do
		segments[i] = Screen.frame(strip, { BackgroundTransparency = 0, BackgroundColor3 = Theme.PanelDeep })
	end
	local previousTotal = -1
	local previousAltitude = -1

	return {
		root = root,
		hideTooltip = toolbar.hideTooltip,
		progress = function(question: number, total: number)
			count.Text = if total == 0 then `Q {question}` else `Q {question}/{total}`
			local segmentCount = if total == 0 then 10 else total
			if previousTotal ~= total then
				previousTotal = total
				local row = {}
				for i, segment in segments do
					segment.Visible = i <= segmentCount
					if i <= segmentCount then
						table.insert(row, segment)
					end
				end
				Screen.columns(strip, row, 2)
			end
			for i = 1, segmentCount do
				local segment = segments[i] :: Frame
				local filled = if total == 0 then (question - 1) % segmentCount + 1 else question
				segment.BackgroundColor3 = if i == filled
					then Theme.Gold
					elseif i < filled then Theme.Mint
					else Theme.PanelDeep
			end
		end,
		stats = function(score: number, personal: number)
			points.Text = Screen.format(score) .. " pts"
			best.Text = "Best " .. Screen.format(personal) .. "m"
		end,
		altitude = function(value: number)
			toolbar.altitude(value)
			local rounded = math.round(value)
			if previousAltitude ~= rounded then
				previousAltitude = rounded
				altitude.Text = Screen.format(rounded) .. "m"
			end
		end,
		layout = function(width: number, safeX: number, safeY: number, safeRight: number): number
			local narrow = width < 640
			local left = math.max(10, safeX)
			local right = math.max(10, safeRight)
			stats.Position = UDim2.fromOffset(left, safeY)
			stats.Size = UDim2.fromOffset(
				if narrow then math.clamp(width - left - right - 4 * Theme.MinTouch - 16, 70, 145) else 175,
				76
			)
			progress.Position = UDim2.new(0.5, 0, 0, safeY + (if narrow then 82 else 0))
			progress.Size = UDim2.fromOffset(if narrow then 170 else 200, if narrow then 42 else 47)
			return toolbar.layout(right, safeY)
		end,
	}
end

return Hud
