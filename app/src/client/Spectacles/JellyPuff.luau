--!strict
local Kit = require(script.Parent.Kit)

-- Climb accents only: a few clean bubbles drifting up past the bell. No ribbon wakes or ghost blobs.
return function(kit: Kit.Tools, _ctx: Kit.Context): Kit.Recipe
	kit.emitter({
		kind = "bubble",
		burstPhase = 0.34,
		burstEvery = 1,
		burst = 3,
		trickle = 0.6,
		direction = Vector2.new(0, -1),
		speed = 34,
		lifetime = 0.8,
		size = 5,
		offset = Vector2.new(0, 46),
		colors = { Color3.fromHex("#C8EFF5"), Color3.fromHex("#FFB4E1") },
	})

	return { frequency = 1.55, step = function() end }
end
