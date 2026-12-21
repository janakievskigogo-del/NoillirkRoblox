--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Config = require(Shared.Config)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local DIAMETER = 54
local SEGMENTS = 48
local ANGLE = 2 * math.pi / SEGMENTS
local RADIUS = 20
local THICKNESS = 3
local CHORD = 2 * RADIUS * math.sin(ANGLE / 2)
local APOTHEM = RADIUS * math.cos(ANGLE / 2)

local Sounds = require(script.Parent.Parent.Sounds)

local Timer = {}

function Timer.create(parent: Instance, total: number?)
	local shell = Screen.frame(
		parent,
		{ Name = "Timer", Size = UDim2.fromOffset(DIAMETER, DIAMETER), AnchorPoint = Vector2.new(0, 0.5) }
	)
	local face = Screen.frame(shell, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	})
	local pulse: UIScale = Ui.make("UIScale", { Parent = face })
	local digits = Screen.label(face, "", {
		Font = Theme.Mono,
		MaxTextSize = 20,
		Size = UDim2.fromScale(1, 1),
	})
	Screen.singleLine(digits)
	local segments = {}
	for i = 1, SEGMENTS do
		local angle = (i - 0.5) * ANGLE
		local dx, dy = math.cos(angle), math.sin(angle)
		local x, y = dy * APOTHEM, -dx * APOTHEM
		local position = UDim2.fromScale(0.5 + x / DIAMETER, 0.5 + y / DIAMETER)
		local size = UDim2.new((CHORD + 0.5) / DIAMETER, 0, 0, THICKNESS)
		local function segment(color: Color3, z: number): Frame
			return Screen.frame(face, {
				BackgroundTransparency = 0,
				BackgroundColor3 = color,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = position,
				Size = size,
				Rotation = math.deg(angle),
				ZIndex = z,
			})
		end
		segment(Theme.PromptEdge, 1)
		segments[i] = { fill = segment(Theme.Gold, 2), x = x, y = y, dx = dx, dy = dy, fraction = 1 }
	end

	local lastDigits = -1
	local lastColor = Theme.Gold
	return shell,
		function(seconds: number)
			local remaining = math.clamp(seconds, 0, total or Config.RoundSeconds)
			local whole = math.ceil(remaining)
			if whole ~= lastDigits then
				if lastDigits >= 0 and whole > 0 and whole <= 5 then
					Sounds.play("tick")
				end
				lastDigits = whole
				digits.Text = tostring(whole)
			end

			local color = Theme.Gold:Lerp(Theme.Coral, math.clamp((5 - remaining) / 5, 0, 1))
			if color ~= lastColor then
				lastColor = color
				for _, segment in segments do
					segment.fill.BackgroundColor3 = color
				end
				digits.TextColor3 = if remaining <= 5 then color else Theme.InkOnDark
			end
			local sinceTick = whole - remaining
			pulse.Scale = if not Screen.reduceMotion
					and remaining > 0
					and remaining <= 5
				then 1 + 0.07 * math.max(0, 1 - sinceTick / 0.24) ^ 2
				else 1

			local active = (if Screen.reduceMotion then whole else remaining)
				* SEGMENTS
				/ (total or Config.RoundSeconds)
			for i, segment in segments do
				local fraction = math.clamp(active - i + 1, 0, 1)
				if fraction ~= segment.fraction then
					segment.fraction = fraction
					local fill = segment.fill
					fill.Visible = fraction > 0
					if fraction > 0 then
						-- Keep the leading end of the chord fixed as its trailing end retracts.
						local shift = (fraction - 1) * CHORD / 2
						fill.Position = UDim2.fromScale(
							0.5 + (segment.x + segment.dx * shift) / DIAMETER,
							0.5 + (segment.y + segment.dy * shift) / DIAMETER
						)
						local length = CHORD * fraction
						fill.Size = UDim2.new((length + 0.5) / DIAMETER, 0, 0, THICKNESS)
						fill.BackgroundTransparency = 1 - math.min(1, length + 0.25)
					end
				end
			end
		end
end

return Timer
