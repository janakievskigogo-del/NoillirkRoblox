--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local russet, copper, cream =
		Color3.fromHex("#954929"), Color3.fromHex("#CF7842"), Color3.fromHex("#F6D6A3")
	local tail = kit.group(ctx.back, -13, 8)
	kit.soft(tail, -12, -9, 22, 33, russet).Rotation = -49
	kit.soft(tail, -28, -24, 30, 39, copper).Rotation = -37
	kit.soft(tail, -31, -38, 24, 18, cream).Rotation = 14
	kit.soft(tail, -22, -39, 12, 15, cream).Rotation = -27
	kit.soft(tail, -34, -26, 5, 13, cream, 0.42).Rotation = -32
	kit.particles(ctx.front, 10, function(parent: Instance, i: number)
		if i % 3 == 0 then
			local acorn = kit.soft(parent, 0, 0, 8, 10, Color3.fromHex("#BB8351"))
			kit.soft(acorn, 4, 2, 11, 5, Color3.fromHex("#75442D"))
			kit.soft(acorn, 5, -1, 2, 4, russet).Rotation = 20
			return acorn
		end
		local leaf =
			kit.soft(parent, 0, 0, 12, 5, if i % 2 == 0 then copper else Color3.fromHex("#EEB847"), 0.3)
		kit.soft(leaf, 6, 2.5, 8, 1, russet, 0.4)
		return leaf
	end, function(sprite: Frame, i: number, life: number, t: number)
		sprite.Position = UDim2.fromOffset(-76 + i * 39 % 152 + math.sin(life * 6 + i) * 13, -68 + life * 133)
		sprite.Rotation = if i % 3 == 0 then life * 215 else math.sin(t * 2.7 + i) * 47
	end, 2.4)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			tail.Rotation = -13 + math.sin(t * 2.6) * 10
		end,
	}
end
