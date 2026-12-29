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

-- The framed dial: a gold rim in the location's material with a ring of lit cells, on the art's own grid.
local LIT_HIGH, LIT_LOW = Color3.fromHex("#FFE07A"), Color3.fromHex("#F0AE33")
local function dial(parent: Instance, total: number)
	local cell = Screen.cell()
	local size = 21 * cell
	local shell = Screen.frame(
		parent,
		{ Name = "Timer", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0, 0.5) }
	)
	local face = Screen.frame(shell, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	})
	local pulse: UIScale = Ui.make("UIScale", { Parent = face })
	Screen.dress(face, "dial")
	local lit: { { frame: Frame, at: number, high: boolean, x: number, y: number } } = {}
	for y = -10, 10 do
		for x = -10, 10 do
			local reach = math.sqrt(x * x + y * y)
			if reach > 5.3 and reach <= 7.5 then
				local at = math.atan2(x, -y) / (2 * math.pi)
				local high = x + y < 0
				table.insert(lit, {
					at = if at < 0 then at + 1 else at,
					high = high,
					x = x + 10,
					y = y + 10,
					frame = Screen.frame(face, {
						BackgroundTransparency = 0,
						BackgroundColor3 = if high then LIT_HIGH else LIT_LOW,
						Position = UDim2.fromOffset((x + 10) * cell, (y + 10) * cell),
						Size = UDim2.fromOffset(cell, cell),
					}),
				})
			end
		end
	end
	local digits = Screen.label(face, "", {
		Font = Theme.BodyBold,
		MaxTextSize = if cell == 3 then 20 else 15,
		Position = UDim2.fromScale(0.27, 0.27),
		Size = UDim2.fromScale(0.46, 0.46),
		ZIndex = 3,
	})
	Screen.singleLine(digits)
	local lastDigits, lastHeat, lastShown = -1, 0, 1
	return shell,
		function(seconds: number)
			-- A resized window can change the art's cell size mid-question.
			local now = Screen.cell()
			if now ~= cell and now > 0 then
				cell = now
				shell.Size = UDim2.fromOffset(21 * cell, 21 * cell)
				local limit = digits:FindFirstChildOfClass("UITextSizeConstraint")
				if limit then
					limit.MaxTextSize = if cell == 3 then 20 else 15
				end
				for _, spot in lit do
					spot.frame.Position = UDim2.fromOffset(spot.x * cell, spot.y * cell)
					spot.frame.Size = UDim2.fromOffset(cell, cell)
				end
			end
			local remaining = math.clamp(seconds, 0, total)
			local whole = math.ceil(remaining)
			if whole ~= lastDigits then
				if lastDigits >= 0 and whole > 0 and whole <= 5 then
					Sounds.play("timer_tick")
				end
				lastDigits = whole
				digits.Text = tostring(whole)
			end
			local heat = math.clamp((5 - remaining) / 5, 0, 1)
			if heat ~= lastHeat then
				lastHeat = heat
				for _, spot in lit do
					spot.frame.BackgroundColor3 = (if spot.high then LIT_HIGH else LIT_LOW):Lerp(
						Theme.Coral,
						heat
					)
				end
				digits.TextColor3 = if heat > 0 then Theme.Gold:Lerp(Theme.Coral, heat) else Theme.InkOnDark
			end
			pulse.Scale = if not Screen.reduceMotion
					and remaining > 0
					and remaining <= 5
				then 1 + 0.07 * math.max(0, 1 - (whole - remaining) / 0.24) ^ 2
				else 1
			local share = (if Screen.reduceMotion then whole else remaining) / total
			if share ~= lastShown then
				lastShown = share
				for _, spot in lit do
					local on = spot.at < share
					if spot.frame.Visible ~= on then
						spot.frame.Visible = on
					end
				end
			end
		end
end

function Timer.create(parent: Instance, total: number?)
	if Screen.skin then
		return dial(parent, total or Config.RoundSeconds)
	end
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
					Sounds.play("timer_tick")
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
