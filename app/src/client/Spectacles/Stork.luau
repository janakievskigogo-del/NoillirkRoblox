--!strict

local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wings, palette, flap = Feathers.birdSpectacle(ctx, "Stork", 10, -5)

	kit.emitter({
		kind = "feather",
		burstPhase = 0.41,
		burstEvery = 2,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(0, 1),
		speed = 69,
		lifetime = 0.86,
		size = 5,
		offset = Feathers.emitFrom(wings[1], wings[2]),
		stateScale = { sustain = 0.58, decel = 0.22 },
		colors = { palette.core, palette.mid, Color3.fromHex("#455470") },
	})

	return {
		fullSpeed = true,
		frequency = 1.45,
		step = function(dt: number, _clock: number, _alpha: number)
			flap(dt)
		end,
	}
end
