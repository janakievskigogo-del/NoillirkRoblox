--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local glass, ruby, ink = Color3.fromHex("#D8EFFA"), Color3.fromHex("#E63D42"), Color3.fromHex("#231D30")
	local wings = {}
	for _, side in { -1, 1 } do
		local hind = kit.group(ctx.back, side * 5, 2)
		local membrane = kit.soft(hind, side * 22, 0, 46, 16, glass, 0.47)
		kit.soft(membrane, 23, 8, 35, 1.5, Color3.new(1, 1, 1), 0.42)
		local shoulder = kit.group(ctx.back, side * 5, -4)
		local cover = kit.soft(shoulder, side * 21, -2, 44, 28, ruby)
		kit.gradient(cover, ruby, Color3.fromHex("#AE282E"), if side == 1 then 0 else 180)
		for _, dot in { Vector2.new(0.3, 0.38), Vector2.new(0.65, 0.32), Vector2.new(0.52, 0.72) } do
			local spot = kit.soft(cover, 0, 0, 6, 6, ink, 0.1)
			spot.Position = UDim2.fromScale(if side > 0 then dot.X else 1 - dot.X, dot.Y)
		end
		local glint = kit.soft(cover, 0, 0, 9, 2.5, Color3.fromHex("#FFB8AD"), 0.38)
		glint.Position = UDim2.fromScale(0.49, 0.16)
		table.insert(wings, { side = side, hind = hind, shoulder = shoulder })
	end
	kit.particles(ctx.back, 9, function(parent: Instance, i: number)
		local d = 2 + i % 3
		return kit.soft(parent, 0, 0, d, d, Color3.fromHex(if i % 2 == 0 then "#FFE289" else "#FFF1BA"), 0.32)
	end, function(pollen: Frame, i: number, life: number, t: number)
		pollen.Position =
			UDim2.fromOffset(math.sin(i * 2.4) * (18 + 37 * life) + math.sin(t + i) * 6, 10 - life * 73)
	end, 2.3)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			for _, wing in wings do
				wing.shoulder.Rotation = wing.side * (-37 + math.sin(t * 6.5) * 9)
				wing.hind.Rotation = wing.side * (18 + math.sin(t * 16) * 17)
			end
		end,
	}
end
