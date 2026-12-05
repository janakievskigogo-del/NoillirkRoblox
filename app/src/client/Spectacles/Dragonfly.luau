--!strict
local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local cyan, violet = Color3.fromHex("#9EEDE8"), Color3.fromHex("#C9C9FF")
	local vein = Color3.fromHex("#5998AA")
	local wings = {}
	for _, side in { -1, 1 } do
		for k = 2, 1, -1 do
			local wing = Feathers.insect(ctx.back, 4 + side * 7, -1 + (k - 1) * 4, {
				side = side,
				length = if k == 1 then 62 else 48,
				width = if k == 1 then 12 else 10,
				color = if k == 1 then cyan else violet,
				vein = vein,
				pattern = "iridescent",
			})
			table.insert(wings, { wing = wing, fore = k == 1 })
		end
	end
	kit.emitter({
		kind = "spark",
		burstPhase = 0.35,
		burstEvery = 4,
		burst = 5,
		trickle = 2.4,
		direction = Vector2.new(-0.72, 1),
		speed = 106,
		lifetime = 0.51,
		size = 5,
		offset = Feathers.emitFrom(wings[2].wing, wings[4].wing),
		stateScale = { sustain = 0.62, decel = 0.2 },
		colors = { cyan, violet },
	})

	return {
		frequency = 8.4,
		step = function(_dt: number, _t: number, _alpha: number)
			for _, panel in wings do
				local beat = kit.stroke(ctx, if panel.fore then 0 else 0.11)
				local spread = if panel.fore then -33 else 15
				local sweep = if panel.fore then -14 else -11
				Feathers.pose(
					panel.wing,
					spread + 16 * beat + ctx.prep * 13 + sweep * ctx.brake,
					beat * 6 + 8 * ctx.brake,
					0
				)
			end
		end,
	}
end
