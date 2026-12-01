--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local primaries = {
		count = 9,
		length = 150,
		thick = 15,
		spread = 65,
		tilt = 0,
		colors = {
			Color3.fromHex("#D8352A"),
			Color3.fromHex("#F2C230"),
			Color3.fromHex("#2F64C8"),
			Color3.fromHex("#2F64C8"),
		},
		tip = Color3.fromHex("#1E3F8F"),
		alpha = 0,
		tipAlpha = 0.1,
	}
	local coverts = {
		count = 6,
		length = 82,
		thick = 15,
		spread = 55,
		tilt = 4,
		colors = { Color3.fromHex("#D8352A") },
		tip = Color3.fromHex("#F2C230"),
		alpha = 0,
		tipAlpha = 0.05,
	}
	local wings: { Kit.Wing } = {}
	for _, spec in { primaries, coverts } do
		for _, side in { -1, 1 } do
			table.insert(wings, kit.featherWing(ctx.back, side * 6, -2, side, spec))
		end
	end
	local colors = { Color3.fromHex("#D8352A"), Color3.fromHex("#F2C230"), Color3.fromHex("#2F64C8") }
	kit.particles(ctx.back, 12, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 10, 4, colors[i % #colors + 1], 0.32)
	end, function(feather: Frame, i: number, life: number, clock: number)
		local side = if i % 2 == 0 then 1 else -1
		local length = 12 * math.sin(life * math.pi)
		feather.Position =
			UDim2.fromOffset(side * (86 + life * 28) + math.sin(clock * 3 + i) * 14, -20 + life * 91)
		feather.Size = UDim2.fromOffset(length, length * 0.35)
		feather.Rotation = side * 20 + math.sin(clock * 4 + i) * 50
	end, 1.8)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local still = ctx.reduceMotion()
			for _, wing in wings do
				kit.flapWing(wing, clock, math.sin(clock * 5.2) * 22 - 4, if still then 0 else 5)
			end
		end,
	}
end
