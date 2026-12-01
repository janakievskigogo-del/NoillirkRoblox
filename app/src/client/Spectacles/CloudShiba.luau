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
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			nimbus.Position = UDim2.fromOffset(math.sin(clock) * 1.5, math.sin(clock * 2.2) * 3)
			glow.Size = UDim2.fromOffset(151 + math.sin(clock * 2.1) * 5, 51)
			for i, puff in puffs do
				puff.Rotation = math.sin(clock * 1.6 + i) * 4
			end
			for i, wave in waves do
				wave(clock * 3 + i * 0.7)
			end
		end,
	}
end
