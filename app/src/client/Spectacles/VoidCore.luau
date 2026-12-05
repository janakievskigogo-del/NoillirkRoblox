--!strict
local Kit = require(script.Parent.Kit)

local amber = Color3.fromHex("#F59E0B")
local cream = Color3.fromHex("#FEF08A")
local orange = Color3.fromHex("#F97316")
local ice = Color3.fromHex("#BAE6FD")

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local beam = kit.soft(ctx.back, 0, 0, 116, 6, amber, 0.42)
	local light = kit.gradient(beam, orange, orange, 0)
	light.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, orange),
		ColorSequenceKeypoint.new(0.5, cream),
		ColorSequenceKeypoint.new(1, orange),
	})
	light.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	local inner = kit.arc(ctx.back, 8, amber, 0.28)
	local lens = kit.arc(ctx.back, 8, ice, 0.50)
	kit.emitter({
		kind = "spark",
		burstPhase = 0.43,
		burstEvery = 1,
		burst = 5,
		trickle = 4,
		direction = Vector2.new(0, -1),
		speed = 53,
		lifetime = 0.73,
		size = 4,
		offset = function(i)
			return Vector2.new(math.cos(i * 2.4) * 24, math.sin(i * 2.4) * 29)
		end,
		colors = { orange, amber, cream },
	})

	local function pose(clock: number)
		local pulse = math.sin(clock * 5.6)
		beam.Size = UDim2.fromOffset(116 + pulse * 6, 6 + pulse * 2)
		inner(0, 0, 24, 30, clock * 2, clock * 2 + 2.5, 3)
		lens(0, 0, 43, 46, -clock * 1.4 + 2.2, -clock * 1.4 + 4.65, 2)
	end
	return {
		frequency = 1.34,
		step = function(_dt, clock)
			pose(clock)
		end,
		rest = function()
			pose(0)
		end,
	}
end
