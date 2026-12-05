--!strict
local Kit = require(script.Parent.Kit)

local cyan = Color3.fromHex("#38BDF8")
local pale = Color3.fromHex("#A5F3FC")
local white = Color3.fromHex("#F0FDFF")

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local wake = kit.group(ctx.back, -42, 1)
	wake.Rotation = 174
	local current = kit.ribbon(wake, 0, 0, 100, 9, 15, cyan, 11)
	local foam = kit.ribbon(wake, 2, -2, 82, 9, 6, pale, 9)
	local mist = {}
	for i = 1, 7 do
		local cloud = kit.soft(wake, i * 12, 0, 24 + i * 2, 17 + i, cyan, 0.63)
		local gradient = kit.gradient(cloud, cyan, pale, 0)
		gradient.Transparency = NumberSequence.new(0, 1)
		mist[i] = cloud
	end
	kit.emitter({
		kind = "bubble",
		burstPhase = 0.32,
		burstEvery = 1,
		burst = 4,
		trickle = 4,
		direction = Vector2.new(-0.12, -1),
		speed = 46,
		gravity = 0,
		lifetime = 1.18,
		size = 7,
		offset = function(i)
			return Vector2.new(-43 - i % 5 * 8, 2)
		end,
		colors = { pale, white, cyan },
	})
	local function pose(clock: number, phase: number)
		wake.Rotation = 171 + math.sin(phase) * 12
		current(phase)
		foam(phase - 0.18)
		for i, cloud in mist do
			cloud.Position = UDim2.fromOffset(i * 12, math.sin(phase + i * 0.6) * (6 + i))
			cloud.BackgroundTransparency = 0.60 + 0.15 * math.sin(clock * 2.8 - i * 0.61)
		end
	end
	return {
		frequency = 0.94,
		step = function(_dt, clock)
			pose(clock, ctx.phase * math.pi * 2)
		end,
		rest = function()
			pose(0, 0)
		end,
		bodyMotion = function(_, phase)
			local wave = phase * math.pi * 2
			return 12 * math.sin(wave), 4 * math.cos(wave)
		end,
	}
end
