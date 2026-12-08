--!strict
local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local glass, ruby = Color3.fromHex("#D8EFFA"), Color3.fromHex("#E63D42")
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
		local shoulder = kit.bodyAnchor(body, model, ctx.back, Vector2.new(side * 9, 2))
		-- The sprite's own spotted shell half takes over the old shell-wing motion, so no second copy is drawn.
		local shell = assert(model:FindFirstChild(if side < 0 then "ShellLeft" else "ShellRight", true), "Ladybug shell half") :: Frame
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
		visibility = function(visible: boolean)
			if not visible then
				for _, wing in wings do
					wing.shell.Rotation = 0
				end
			end
		end,
		afterBody = function()
			local stroke = kit.stroke(ctx)
			local tilt = body.Rotation + model.Rotation
			for _, wing in wings do
				local p = wing.shoulder()
				wing.hind.shoulder.Position = UDim2.fromOffset(p.X, p.Y)
				local turn = wing.side * tilt
				-- Same angle the removed shell wings used; the sprite already inherits the body tilt.
				wing.shell.Rotation = wing.side * (-31 + stroke * 6 + ctx.prep * 14 - ctx.brake * 10)
				Feathers.pose(wing.hind, turn + 23 + stroke * 22 + ctx.brake * 18, -8 * ctx.brake, 0)
			end
		end,
	}
end
