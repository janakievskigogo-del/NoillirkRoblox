--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local yuzu = kit.soft(ctx.front, -1, -11, 14, 13, Color3.fromHex("#F6AB30"))
	kit.soft(yuzu, 4, 4, 4, 2, Color3.fromHex("#FFEA9A"), 0.32)
	kit.soft(yuzu, 8, -1, 8, 4, Color3.fromHex("#559344")).Rotation = -28
	local ripple = kit.ring(ctx.back, 0, 36, 66, 11, Color3.fromHex("#A8E3EC"), 1.5, 0.38)
	kit.particles(ctx.front, 8, function(parent: Instance, i: number)
		local color = Color3.fromHex(if i % 3 == 0 then "#E7BA54" else "#74BF78")
		local leaf = kit.soft(parent, 0, 0, 10, 5, color, 0.3)
		kit.soft(leaf, 5, 2.5, 6, 1, Color3.fromHex("#467B53"), 0.4)
		return leaf
	end, function(leaf: Frame, i: number, life: number, t: number)
		leaf.Position = UDim2.fromOffset(-102 + life * 204, -45 + (i % 4) * 19 + math.sin(t * 1.8 + i) * 9)
		leaf.Rotation = 22 + math.sin(life * 9 + i) * 40
	end, 3)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local bounce = (1 - math.cos(t * 3.2)) * 0.5
			yuzu.Position = UDim2.fromOffset(-1 + math.sin(t * 1.6) * 2, -10 - 5 * bounce)
			yuzu.Rotation = math.sin(t * 1.6) * 8
			ripple.Size = UDim2.fromOffset(66 + bounce * 18, 11 + bounce * 4)
		end,
	}
end
