--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local moonlight, night = Color3.fromHex("#EEE1B9"), Color3.fromHex("#A8BEEC")
	local bark = Color3.fromHex("#8A6440")
	local wings: { Kit.Wing } = {}
	for _, side in { -1, 1 } do
		wings[#wings + 1] = kit.featherWing(ctx.back, side * 10, -2, side, {
			count = 6,
			length = 58,
			thick = 11,
			spread = 38,
			tilt = -4,
			colors = { bark, moonlight },
			tip = Color3.fromHex("#61566D"),
			tipAlpha = 0.15,
		})
	end
	local moon = kit.crescent(ctx.back, -37, -35, 28, moonlight)
	moon.Rotation = -16
	local eyes = {
		kit.ring(ctx.front, -6.5, -7, 8, 8, Color3.fromHex("#FFD46C"), 1.5, 0.24),
		kit.ring(ctx.front, 5.5, -7, 8, 8, Color3.fromHex("#FFD46C"), 1.5, 0.24),
	}
	local wind = {
		kit.ring(ctx.back, -2, 14, 90, 20, night, 1.5, 0.52),
		kit.ring(ctx.back, 4, 26, 66, 13, moonlight, 1, 0.6),
	}
	kit.particles(ctx.back, 9, function(parent: Instance, i: number)
		local feather =
			kit.soft(parent, 0, 0, 6, 17, if i % 2 == 0 then moonlight else Color3.fromHex("#AD9074"), 0.33)
		kit.link(feather, Vector2.new(2, 15), Vector2.new(4, 3), Color3.fromHex("#897D84"), 0.38, 1)
		return feather
	end, function(feather: Frame, i: number, life: number, _t: number)
		local sway = math.sin(life * 7 + i)
		feather.Position = UDim2.fromOffset(-75 + i * 37 % 150 + sway * 14, -78 + life * 137)
		feather.Rotation = 10 + sway * 47
	end, 3.2)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local swell = math.sin(t * 2.1)
			for _, wing in wings do
				kit.flapWing(wing, t, swell * 4, if ctx.reduceMotion() then 0 else 1.3)
			end
			for _, eye in eyes do
				eye.Size = UDim2.fromOffset(8 + swell, 8 + swell)
			end
			for i, ring in wind do
				ring.Rotation = -10 + math.sin(t * 1.4 + i) * 4
				ring.Size = UDim2.fromOffset(112 - i * 22 + swell * 7, 26 - i * 6)
			end
		end,
	}
end
