--!strict
local Kit = require(script.Parent.Kit)

-- Separate gold and orange square embers fall away below the bird, shrinking and fading as they linger. A tight
-- vertical streak of them trails the launch.
return function(kit: Kit.Tools, _ctx: Kit.Context): Kit.Recipe
	local colors = { Color3.fromHex("#FFD426"), Color3.fromHex("#FF5400"), Color3.fromHex("#FF9F1C") }
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.05,
		burstEvery = 1,
		burst = 2,
		trickle = 4,
		direction = Vector2.new(0, 1),
		speed = 34,
		lifetime = 1.1,
		size = 9,
		spread = 0.25,
		gravity = 4,
		offset = Vector2.new(0, 62),
		colors = colors,
	})
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.1,
		burstEvery = 1,
		burst = 3,
		trickle = 6,
		direction = Vector2.new(0, 1),
		speed = 70,
		lifetime = 0.5,
		size = 6,
		spread = 0.04,
		gravity = 0,
		offset = Vector2.new(0, 70),
		colors = colors,
	})

	return {
		frequency = 1.8,
		step = function() end,
	}
end
