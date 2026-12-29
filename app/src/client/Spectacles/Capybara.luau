--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local yuzu = kit.soft(ctx.front, -1, -11, 14, 13, Color3.fromHex("#F6AB30"))
	yuzu.Name = "Yuzu" -- put away under a crown (Mascot)
	kit.soft(yuzu, 4, 4, 4, 2, Color3.fromHex("#FFEA9A"), 0.32)
	kit.soft(yuzu, 8, -1, 8, 4, Color3.fromHex("#559344")).Rotation = -28
	local ripple = kit.ring(ctx.back, 0, 36, 66, 11, Color3.fromHex("#A8E3EC"), 1.5, 0.38)
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.42,
		burstEvery = 2,
		burst = 3,
		trickle = 0,
		direction = Vector2.new(-0.18, 1),
		speed = 26,
		lifetime = 0.62,
		size = 4,
		offset = Vector2.new(-4, 17),
		colors = { Color3.fromHex("#74BF78"), Color3.fromHex("#E7BA54") },
	})

	return {
		frequency = 1.05,
		step = function(_dt: number, t: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			local bounce = (1 - math.cos(cycle)) * 0.5 * ctx.power
			yuzu.Position =
				UDim2.fromOffset(-1 + math.sin(t * 1.6) * 2, -10 - 5 * bounce + 4 * ctx.prep + 6 * ctx.brake)
			yuzu.Rotation = math.sin(t * 1.6) * 8 - 14 * ctx.brake
			ripple.Size = UDim2.fromOffset(66 + bounce * 18 + 23 * ctx.brake, 11 + bounce * 4 - 4 * ctx.brake)
		end,
	}
end
