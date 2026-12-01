--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local green, lime = Color3.fromHex("#53945B"), Color3.fromHex("#A2CB75")
	local pads = {}
	for _, side in { -1, 1 } do
		local hip = kit.group(ctx.back, side * 12, 13)
		kit.soft(hip, side * 4, 3, 17, 9, green).Rotation = side * -26
		kit.soft(hip, side * 9, 8, 7, 12, lime).Rotation = side * -19
		for toe = 1, 3 do
			kit.soft(hip, side * (7 + toe * 2.5), 12 + toe % 2, 4, 3, lime)
		end
		table.insert(pads, { hip = hip, side = side })
	end
	local surface = kit.ring(ctx.back, 0, 37, 70, 12, Color3.fromHex("#85D7DF"), 2, 0.35)
	kit.particles(ctx.back, 11, function(parent: Instance, i: number)
		return kit.soft(
			parent,
			0,
			0,
			4 + i % 2,
			7 + i % 3,
			Color3.fromHex(if i % 2 == 0 then "#71D7E8" else "#C8F5F7"),
			0.35
		)
	end, function(drop: Frame, i: number, life: number, _t: number)
		local side = if i % 2 == 0 then -1 else 1
		local dx = 32 + i % 4 * 11
		local height = 21 + i % 3 * 9
		drop.Position =
			UDim2.fromOffset(side * (12 + dx * life), 32 - 4 * height * life * (1 - life) + 6 * life)
		drop.Rotation = math.deg(math.atan2(side * dx, 4 * height * (1 - 2 * life) - 6))
	end, 0.9)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local tuck = (1 + math.cos(t * 4.6)) * 0.5
			for _, pad in pads do
				pad.hip.Rotation = pad.side * (16 - 46 * tuck)
				pad.hip.Position = UDim2.fromOffset(pad.side * (12 + tuck * 2), 16 - tuck * 5)
			end
			surface.Size = UDim2.fromOffset(68 + tuck * 22, 11 + tuck * 4)
		end,
	}
end
