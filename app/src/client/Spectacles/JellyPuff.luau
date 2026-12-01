--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local pink, lilac, glass = Color3.fromHex("#FFB4E1"), Color3.fromHex("#D5ACF3"), Color3.fromHex("#C8EFF5")
	local bell = kit.soft(ctx.back, 0, 2, 53, 31, pink, 0.56)
	local rim = kit.ring(ctx.back, 0, 11, 48, 10, lilac, 2, 0.48)
	local tentacles = {}
	for k = 1, 6 do
		local root = kit.group(ctx.back, -17.5 + (k - 1) * 7, 11)
		root.Rotation = 90
		local long = k == 2 or k == 5
		local update = kit.ribbon(
			root,
			0,
			0,
			if long then 48 else 33 + k % 3 * 3,
			if long then 4 else 2.8,
			if long then 3 else 2,
			if k % 2 == 0 then lilac else pink,
			7
		)
		table.insert(tentacles, { root = root, update = update })
	end
	kit.particles(ctx.back, 13, function(parent: Instance, i: number)
		local d = 5 + i % 4 * 2
		local bubble = kit.ring(parent, 0, 0, d, d, glass, 1.25, 0.32)
		kit.soft(bubble, d * 0.32, d * 0.26, 2.4, 1.4, Color3.new(1, 1, 1), 0.35)
		return bubble
	end, function(bubble: Frame, i: number, life: number, t: number)
		bubble.Position = UDim2.fromOffset(
			math.cos(i * 2.4) * (19 + life * 42) + math.sin(t * 1.5 + i) * 7,
			41 - life * (107 + i % 4 * 13)
		)
	end, 2.55)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local pulse = math.max(0, math.sin(t * 4))
			bell.Size = UDim2.fromOffset(53 - pulse * 6, 31 + pulse * 6)
			bell.Position = UDim2.fromOffset(0, 2 - pulse * 3)
			rim.Size = UDim2.fromOffset(48 - pulse * 7, 10 + pulse * 2)
			for k, strand in tentacles do
				strand.root.Rotation = 90 + math.sin(t * 2.8 + k * 0.8) * 7
				strand.root.Position =
					UDim2.fromOffset((-17.5 + (k - 1) * 7) * (1 - pulse * 0.12), 11 - pulse * 3)
				strand.update(t * 3.4 - k * 0.7)
			end
		end,
	}
end
