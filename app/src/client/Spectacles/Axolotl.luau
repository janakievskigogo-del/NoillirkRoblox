--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, _ctx: Kit.Context): Kit.Recipe
	kit.emitter({
		kind = "spark",
		burstPhase = 0.41,
		burstEvery = 1,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-0.84, 0.6),
		speed = 42,
		lifetime = 0.77,
		size = 4,
		offset = Vector2.new(-20, 14),
		colors = { Color3.fromHex("#8DE8F5"), Color3.fromHex("#FFF3FB"), Color3.fromHex("#F694BD") },
	})

	return { frequency = 1.48, step = function() end }
end
