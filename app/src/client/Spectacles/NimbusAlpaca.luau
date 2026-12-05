--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local vapor, shadow, sky = Color3.fromHex("#F5F5FF"), Color3.fromHex("#D1D1EF"), Color3.fromHex("#A7DEEF")
	local cloud = kit.group(ctx.back, 0, 27)
	kit.soft(cloud, 0, 4, 82, 17, shadow, 0.31)
	local puffs = {}
	for k = 1, 5 do
		local d = 31 - math.abs(k - 3) * 4
		puffs[k] = kit.soft(cloud, (k - 3) * 15, 0, d, d * 0.65, vapor, 0.1)
	end
	local scarf = kit.group(ctx.back, -2, -8)
	scarf.Rotation = -164
	local silk = kit.ribbon(scarf, 0, 0, 34, 3, 6, Color3.fromHex("#E9857D"), 7)
	local hem = kit.ribbon(scarf, 0, 2, 32, 3, 1.5, Color3.fromHex("#FFD8A3"), 7)
	local wind = {}
	for _, side in { -1, 1 } do
		local gust = kit.group(ctx.back, side * 27, 20)
		gust.Rotation = if side > 0 then -17 else -163
		table.insert(wind, kit.ribbon(gust, 0, 0, 52, 6, 2, sky, 7))
	end
	kit.emitter({
		kind = "wisp",
		burstPhase = 0.39,
		burstEvery = 2,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-0.83, 0.5),
		speed = 47,
		lifetime = 0.86,
		size = 5,
		offset = Vector2.new(-24, 26),
		colors = { vapor, shadow, sky },
	})

	return {
		frequency = 1.25,
		step = function(_dt: number, t: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			local compression = 4 * ctx.prep + 6 * ctx.brake
			cloud.Position = UDim2.fromOffset(-5 * ctx.brake, 27 + math.sin(cycle) * 3 * ctx.power)
			scarf.Rotation = -164 - 12 * ctx.power + 25 * ctx.brake
			for i, puff in puffs do
				puff.Position = UDim2.fromOffset(
					(i - 3) * (15 + compression),
					math.abs(i - 3) * 1.3 + math.sin(t * 2 - i * 0.6) * 2 + compression
				)
			end
			silk(t * 4)
			hem(t * 4)
			for i, update in wind do
				update(t * 2.8 + i)
			end
		end,
	}
end
