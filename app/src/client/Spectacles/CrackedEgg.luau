--!strict
-- The egg flies on its balloons alone: a few crumbs of shell fall away on the way up.
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, _ctx: Kit.Context)
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.42,
		burstEvery = 2,
		burst = 2,
		trickle = 0,
		direction = Vector2.new(-0.18, 1),
		speed = 26,
		lifetime = 0.62,
		size = 3,
		offset = Vector2.new(0, 24),
		colors = { Color3.fromHex("#F6E6C8"), Color3.fromHex("#CF9A6B") },
	})
	return {
		frequency = 1.05,
		step = function() end,
	}
end
