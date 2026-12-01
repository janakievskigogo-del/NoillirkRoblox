--!strict

local Kit = require(script.Parent.Kit)
local jade = Color3.fromHex("#3FAF88")
local celadon = Color3.fromHex("#B1EBC8")
local gold = Color3.fromHex("#F4CA6D")

return function(kit: Kit.Tools, ctx: Kit.Context)
	-- Two inclined coils echo the long dragon rising out of the clouds.
	local coil = kit.group(ctx.back, -8, 10)
	coil.Rotation = -154
	local body = kit.ribbon(coil, 0, 0, 104, 17, 12, jade, 18)
	local ridge = kit.ribbon(coil, 0, -3, 104, 17, 3, gold, 18)
	local belly = kit.ribbon(coil, 0, 3, 104, 17, 3, celadon, 18)
	local winds = {}
	for i = 1, 3 do
		local wind = kit.ring(ctx.back, 0, 0, 43 + i * 9, 12 + i * 2, gold, 1.5, 0.45)
		wind.Rotation = -31
		winds[i] = wind
	end
	kit.particles(ctx.front, 13, function(parent: Instance, i: number)
		local spark = kit.soft(parent, 0, 0, 3, 8, if i % 2 == 0 then celadon else gold, 0.32)
		kit.soft(spark, 1.5, 4, 6, 2, if i % 2 == 0 then celadon else gold, 0.35)
		return spark
	end, function(f: Frame, i: number, life: number)
		local angle = life * 8 + i * 2.4
		f.Position =
			UDim2.fromOffset(-10 - 90 * life + 20 * math.cos(angle), 15 - 73 * life + 9 * math.sin(angle))
		f.Rotation = angle * 15
	end, 2.3)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local phase = clock * 1.8
			body(phase)
			ridge(phase)
			belly(phase)
			coil.Rotation = -154 + math.sin(phase * 0.6) * 5
			for i, wind in winds do
				local turn = phase + i * 2.2
				wind.Position =
					UDim2.fromOffset(-8 - i * 25 + math.cos(turn) * 5, 16 - i * 14 + math.sin(turn) * 4)
				wind.Rotation = -31 + 7 * math.cos(turn)
			end
		end,
	}
end
