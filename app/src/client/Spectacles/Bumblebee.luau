--!strict
local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local pollen = Color3.fromHex("#EEB138")
	local membrane, vein = Color3.fromHex("#DEF5FF"), Color3.fromHex("#83B7C2")
	local wings = {}
	for _, side in { -1, 1 } do
		local echo = Feathers.insect(ctx.back, side * 4, -8, {
			side = side,
			length = 38,
			width = 15,
			cell = 3,
			color = membrane,
			vein = vein,
			pattern = "blur",
		})
		local hind = Feathers.insect(ctx.back, side * 4, -3, {
			side = side,
			length = 26,
			width = 11,
			color = membrane,
			vein = vein,
		})
		local fore = Feathers.insect(ctx.back, side * 4, -8, {
			side = side,
			length = 36,
			width = 15,
			cell = 3,
			color = membrane,
			vein = vein,
		})
		table.insert(wings, { echo = echo, fore = fore, hind = hind })
	end
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.35,
		burstEvery = 3,
		burst = 6,
		trickle = 2.1,
		direction = Vector2.new(0, 1),
		speed = 55,
		lifetime = 0.58,
		size = 6,
		offset = Feathers.emitFrom(wings[1].fore, wings[2].fore),
		stateScale = { sustain = 0.66, decel = 0.22 },
		colors = { pollen, Color3.fromHex("#FFF1A3") },
	})

	return {
		frequency = 7.5,
		step = function(_dt: number, _t: number, _alpha: number)
			local stroke = kit.stroke(ctx)
			local delayed = kit.stroke(ctx, 0.14)
			for _, pair in wings do
				Feathers.pose(pair.fore, -43 + stroke * 21 + ctx.prep * 22 - ctx.brake * 24, stroke * 8, 0)
				Feathers.pose(pair.hind, 9 + delayed * 17 + ctx.brake * 28, delayed * 5, 0)
				pair.echo.shoulder.Visible = ctx.power > 0.4
				Feathers.pose(pair.echo, -36 + delayed * 21, delayed * 8, 0)
			end
		end,
	}
end
