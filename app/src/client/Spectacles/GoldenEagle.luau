--!strict

local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wings, palette, flap = Feathers.birdSpectacle(ctx, "GoldenEagle", 10, -5)

	kit.emitter({
		kind = "feather",
		burstPhase = 0.4,
		burstEvery = 2,
		burst = 5,
		trickle = 1.3,
		direction = Vector2.new(0, 1),
		speed = 91,
		lifetime = 0.79,
		size = 6,
		offset = Feathers.emitFrom(wings[1], wings[2]),
		stateScale = { sustain = 0.58, decel = 0.18 },
		colors = { palette.mid, palette.tip, palette.quill },
	})

	return {
		fullSpeed = true,
		frequency = 1.6,
		step = function(dt: number, _clock: number, _alpha: number)
			flap(dt)
		end,
	}
end
