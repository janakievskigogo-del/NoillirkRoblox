--!strict

local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wings, palette, flap = Feathers.birdSpectacle(ctx, "Macaw", 10, -8)
	kit.emitter({
		kind = "feather",
		burstPhase = 0.39,
		burstEvery = 1,
		burst = 5,
		trickle = 1.1,
		direction = Vector2.new(0.06, 1),
		speed = 113,
		lifetime = 0.68,
		size = 6,
		offset = Feathers.emitFrom(wings[1], wings[2]),
		stateScale = { sustain = 0.73, decel = 0.27 },
		colors = { palette.core, palette.mid, Color3.fromHex("#3C80E9") },
	})

	return {
		fullSpeed = true,
		frequency = 1.92,
		step = function(dt: number, _clock: number, _alpha: number)
			flap(dt)
		end,
	}
end
