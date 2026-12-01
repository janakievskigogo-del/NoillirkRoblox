--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local honey = Color3.fromHex("#FFB347")
	local flame = Color3.fromHex("#FFD15A")
	local hot = Color3.fromHex("#FFF6C2")
	local warmth = kit.soft(ctx.back, 0, -19, 92, 76, honey, 0.77)
	local ropes = kit.group(ctx.back, 0, -3)
	for _, side in { -1, 1 } do
		kit.link(
			ropes,
			Vector2.new(side * 17, -12),
			Vector2.new(side * 7, 16),
			Color3.fromHex("#9B693B"),
			0.23,
			2
		)
	end
	local burner = kit.soft(ctx.front, 0, 5, 14, 20, flame, 0.34)
	burner.AnchorPoint = Vector2.new(0.5, 1)
	local core = kit.soft(ctx.front, 0, 5, 6, 13, hot, 0.35)
	core.AnchorPoint = Vector2.new(0.5, 1)
	kit.particles(ctx.back, 12, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 14, 11, if i % 2 == 0 then Color3.fromHex("#FFFFFF") else hot, 0.68)
	end, function(puff: Frame, i: number, life: number, clock: number)
		local size = (6 + i % 4 * 3 + life * 4) * math.sin(life * math.pi)
		puff.Position = UDim2.fromOffset(((i % 7) - 3) * 18 + math.sin(clock + i) * 9, 50 - life * 145)
		puff.Size = UDim2.fromOffset(size * 1.4, size)
	end, 2.7)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local roar = 0.6 + 0.4 * math.abs(math.sin(clock * 7))
			warmth.Size = UDim2.fromOffset(80 + 17 * roar, 70 + 13 * roar)
			burner.Size = UDim2.fromOffset(8 + roar * 4, 10 + roar * 12)
			core.Size = UDim2.fromOffset(4 + roar * 3, 6 + roar * 8)
			ropes.Rotation = math.sin(clock * 1.8) * 3.5
		end,
	}
end
