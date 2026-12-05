--!strict
local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local moonlight, night = Color3.fromHex("#EEE1B9"), Color3.fromHex("#A8BEEC")
	local wings, _palette, flap = Feathers.birdSpectacle(ctx, "Owl", 10, -2)
	local moon = kit.crescent(ctx.back, -37, -35, 28, moonlight)
	moon.Rotation = -16
	kit.emitter({
		kind = "feather",
		burstPhase = 0.42,
		burstEvery = 2,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-0.13, 1),
		speed = 47,
		lifetime = 0.94,
		size = 5,
		offset = Feathers.emitFrom(wings[1], wings[2]),
		stateScale = { sustain = 0.55, decel = 0.22 },
		colors = { moonlight, Color3.fromHex("#AD9074"), night },
	})

	return {
		fullSpeed = true,
		frequency = 1.4,
		step = function(dt)
			flap(dt)
		end,
	}
end
