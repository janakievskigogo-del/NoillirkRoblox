--!strict
local Kit = require(script.Parent.Kit)

-- Subtle pale air flecks slip away below the owl. Its wings are part of the sprite.
return function(kit: Kit.Tools, _ctx: Kit.Context): Kit.Recipe
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.3,
		burstEvery = 1,
		burst = 1,
		trickle = 2,
		direction = Vector2.new(0, 1),
		speed = 30,
		lifetime = 0.8,
		size = 3,
		spread = 0.5,
		gravity = 0,
		offset = Vector2.new(0, 38),
		colors = { Color3.fromHex("#E4E2DC"), Color3.fromHex("#CFCCC4") },
	})
	return {
		frequency = 1.4,
		step = function() end,
	}
end
