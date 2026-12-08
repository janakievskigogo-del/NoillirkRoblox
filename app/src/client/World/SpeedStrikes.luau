--!strict
local Art = require(script.Parent.Art)

local SpeedStrikes = {}

local COUNT_RANGES = {
	{ 0, 1 },
	{ 2, 3 },
	{ 5, 7 },
	{ 9, 12 },
	{ 14, 18 },
	{ 20, 26 },
}
local POOL_SIZE = 26
-- Quiet (Village, below 750 m) bursts: about a third of the tier's strikes, never more than five.
local QUIET_CAP = 5
local ROTATION = 30
local DRIFT = math.tan(math.rad(ROTATION))
local TAIL_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.78, 0.42),
	NumberSequenceKeypoint.new(1, 0),
})

local function tint(hex: string): ColorSequence
	local color = Color3.fromHex(hex)
	return ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.4))
end

local CYAN = tint("#22D3EE")
local GOLD = tint("#FACC15")

function SpeedStrikes.create(parent: Frame, random: Random?)
	local rng = random or Random.new()
	local pool = {}
	for i = 1, POOL_SIZE do
		local frame =
			Art.box(parent, 0, 0, rng:NextNumber(1, 1.5), rng:NextNumber(18, 32), Color3.new(1, 1, 1))
		frame.Name = "SpeedStrike"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Rotation = ROTATION
		frame.Visible = false
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = if i % 2 == 1 then CYAN else GOLD
		gradient.Transparency = TAIL_FADE
		gradient.Parent = frame
		pool[i] = { frame = frame, x = 0, y = 0, speed = rng:NextNumber(0.8, 1.2) }
	end

	local count, shown, pace = 0, 0, 0
	return {
		start = function(tierIndex: number?, quiet: boolean?)
			local range = if tierIndex then COUNT_RANGES[tierIndex] else nil
			count = if range then rng:NextInteger(range[1], range[2]) else 0
			if quiet then
				count = math.min(QUIET_CAP, math.ceil(count / 3))
			end
			pace = 0.8 + (tierIndex or 1) * 0.09
			for i = 1, count do
				local strike = pool[i]
				strike.x = rng:NextNumber()
				strike.y = rng:NextNumber()
			end
		end,
		update = function(dt: number, intensity: number)
			local size = parent.AbsoluteSize
			local visible = if intensity > 0.01 and size.X > 0 and size.Y > 0 then count else 0
			if visible ~= shown then
				for i = 1, math.max(visible, shown) do
					pool[i].frame.Visible = i <= visible
				end
				shown = visible
			end
			for i = 1, visible do
				local strike = pool[i]
				strike.y = (strike.y + dt * pace * strike.speed) % 1.2
				local x = (strike.x - strike.y * size.Y / size.X * DRIFT + 0.1) % 1.2
				strike.frame.Position = UDim2.fromScale(x - 0.1, strike.y - 0.1)
				strike.frame.BackgroundTransparency = 1 - intensity * 0.85
			end
		end,
	}
end

return SpeedStrikes
