--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local white = Color3.fromHex("#FFFFFF")
	local mist = Color3.fromHex("#DCEBFF")
	local blue = Color3.fromHex("#A8D9FF")
	local nimbus = kit.group(ctx.back, 0, 0)
	local glow = kit.soft(nimbus, -4, 32, 151, 51, Color3.fromHex("#FFE7A8"), 0.73)
	local waves = {}
	for _, side in { -1, 1 } do
		local jet = kit.group(nimbus, side * 39, 36)
		jet.Rotation = if side == 1 then -8 else 188
		table.insert(waves, kit.ribbon(jet, 0, 2, 71, 6, 3, blue, 7))
		table.insert(waves, kit.ribbon(jet, 0, -7, 92, 4, 1.5, white, 8))
	end
	local puffs = {}
	for i, spec in { { -46, 4, 40 }, { -20, -4, 48 }, { 10, -2, 44 }, { 36, 6, 36 }, { -8, 12, 58 } } do
		puffs[i] = kit.soft(
			nimbus,
			spec[1],
			30 + spec[2],
			spec[3],
			spec[3] * 0.62,
			if i == 5 then mist else white,
			0.08
		)
	end
	kit.emitter({
		kind = "wisp",
		burstPhase = 0.36,
		burstEvery = 1,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-0.65, 0.55),
		speed = 49,
		lifetime = 0.8,
		size = 5,
		offset = Vector2.new(-33, 30),
		colors = { white, mist, blue },
	})

	return {
		frequency = 1.25,
		step = function(_dt: number, clock: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			nimbus.Position = UDim2.fromOffset(
				math.sin(clock) * 1.5 + 9 * ctx.brake,
				math.sin(cycle) * 4 * ctx.power + 4 * ctx.prep
			)
			nimbus.Rotation = -7 * ctx.power + 13 * ctx.brake
			glow.Size = UDim2.fromOffset(151 + 15 * ctx.power - 20 * ctx.brake, 51 + 8 * ctx.brake)
			for i, puff in puffs do
				puff.Rotation = math.sin(clock * 1.6 + i) * 4
			end
			for i, wave in waves do
				wave(cycle + i * 0.7)
			end
		end,
	}
end
