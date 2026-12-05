--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local colors = { Color3.fromHex("#9EE4CA"), Color3.fromHex("#D4BDFF"), Color3.fromHex("#FFCE8A") }
	local shell = kit.group(ctx.back, -3, 1)
	local last = Vector2.zero
	for k = 1, 26 do
		local u = k / 26
		local angle = u * math.pi * 3.65
		local nextPoint = Vector2.new(math.cos(angle) * u * 26, math.sin(angle) * u * 21)
		kit.link(shell, last, nextPoint, colors[math.min(3, 1 + math.floor(u * 2.9))], 0.34, 2.4)
		last = nextPoint
	end
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.52,
		burstEvery = 2,
		burst = 3,
		trickle = 0,
		direction = Vector2.new(-0.13, -1),
		speed = 24,
		lifetime = 0.8,
		size = 4,
		offset = Vector2.new(-7, -8),
		colors = colors,
	})

	return {
		frequency = 0.72,
		step = function(_dt: number, _t: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			shell.Rotation = -10 + math.sin(cycle) * 8 * ctx.power + 16 * ctx.brake
			shell.Position = UDim2.fromOffset(-3 - 6 * ctx.brake, 1 - 3 * ctx.prep + 4 * ctx.brake)
		end,
	}
end
