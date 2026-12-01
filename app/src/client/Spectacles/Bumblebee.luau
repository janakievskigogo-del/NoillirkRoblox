--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wings = {}
	for _, side in { -1, 1 } do
		for k = 1, 4 do
			local fore, echo = k <= 2, k % 2 == 0
			local w, h = if fore then 37 else 26, if fore then 16 else 12
			local hinge = kit.group(ctx.back, side * 4, if fore then -8 else -3)
			local wing =
				kit.soft(hinge, side * w / 2, 0, w, h, Color3.fromHex("#DEF5FF"), if echo then 0.83 else 0.47)
			if not echo then
				kit.soft(wing, w / 2, h / 2, w - 7, 1.5, Color3.fromHex("#A2CDD3"), 0.4)
			end
			table.insert(wings, { side = side, hinge = hinge, fore = fore, echo = echo })
		end
	end
	local gold = Color3.fromHex("#EEB138")
	kit.particles(ctx.back, 10, function(parent: Instance, i: number)
		if i % 3 ~= 0 then
			local honey = kit.soft(parent, 0, 0, 6, 9, gold, 0.2)
			kit.soft(honey, 2, 3, 1.5, 3, Color3.fromHex("#FFF1A3"), 0.35)
			return honey
		end
		local comb = kit.group(parent, 0, 0)
		for k = 1, 6 do
			local a, b = (k - 1) * math.pi / 3, k * math.pi / 3
			kit.link(
				comb,
				Vector2.new(math.cos(a), math.sin(a)) * 5,
				Vector2.new(math.cos(b), math.sin(b)) * 5,
				gold,
				0.3,
				1.6
			)
		end
		return comb
	end, function(sprite: Frame, i: number, life: number, t: number)
		if i % 3 == 0 then
			local angle = i * 2.4 + life * 1.2
			sprite.Position = UDim2.fromOffset(math.cos(angle) * (34 + 29 * life), math.sin(angle) * 38)
			sprite.Rotation = 12 + math.sin(t * 2 + i) * 8
		else
			sprite.Position = UDim2.fromOffset((i % 5 - 2) * 9, 14 + life * 52)
			sprite.Size = UDim2.fromOffset(6 - life * 1.8, 8 + life * 5)
		end
	end, 1.65)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			for _, wing in wings do
				local flutter = math.sin(t * 39 + (if wing.fore then 0 else 0.55))
				local angle = if wing.fore then -42 else 8
				wing.hinge.Rotation = wing.side * (angle + (if wing.echo then 17 else flutter * 18))
			end
		end,
	}
end
