--!strict
local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local glass, ruby, ink = Color3.fromHex("#D8EFFA"), Color3.fromHex("#E63D42"), Color3.fromHex("#231D30")
	local body = assert(ctx.body, "Ladybug wings need a stage body")
	local model = assert(body:FindFirstChildWhichIsA("Frame"), "Ladybug wings need the shell rig") :: Frame
	local wings = {}
	for _, side in { -1, 1 } do
		local hind = Feathers.insect(ctx.back, 0, 0, {
			side = side,
			length = 36,
			width = 14,
			cell = 2,
			color = glass,
			vein = Color3.fromHex("#7195AE"),
		})
		local shell = Feathers.insect(ctx.back, 0, 0, {
			side = side,
			length = 23,
			width = 17,
			color = ruby,
			vein = ink,
			pattern = "shell",
		})
		local shoulder = kit.bodyAnchor(body, model, ctx.back, Vector2.new(side * 9, 2))
		table.insert(wings, { hind = hind, shell = shell, shoulder = shoulder, side = side })
	end

	kit.emitter({
		kind = "pollen",
		burstPhase = 0.36,
		burstEvery = 3,
		burst = 4,
		trickle = 1.2,
		direction = Vector2.new(0, 1),
		speed = 49,
		lifetime = 0.65,
		size = 6,
		offset = Feathers.emitFrom(wings[1].hind, wings[2].hind),
		stateScale = { sustain = 0.6, decel = 0.22 },
		colors = { ruby, Color3.fromHex("#FFE289"), Color3.fromHex("#FFF1BA") },
	})

	return {
		frequency = 6.1,
		step = function() end,
		afterBody = function()
			local stroke = kit.stroke(ctx)
			local tilt = body.Rotation + model.Rotation
			for _, wing in wings do
				local p = wing.shoulder()
				local position = UDim2.fromOffset(p.X, p.Y)
				wing.shell.shoulder.Position, wing.hind.shoulder.Position = position, position
				local turn = wing.side * tilt
				Feathers.pose(wing.shell, turn - 31 + stroke * 6 + ctx.prep * 14 - ctx.brake * 10, 0, 0)
				Feathers.pose(wing.hind, turn + 23 + stroke * 22 + ctx.brake * 18, -8 * ctx.brake, 0)
			end
		end,
	}
end
