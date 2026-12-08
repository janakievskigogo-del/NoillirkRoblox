--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, _ctx: Kit.Context)
	local colors = { Color3.fromHex("#9EE4CA"), Color3.fromHex("#D4BDFF"), Color3.fromHex("#FFCE8A") }
	-- The curved shell streak is gone; only the little dew puffs rise from the shell.
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.52,
		burstEvery = 2,
		burst = 3,
		trickle = 0,
		direction = Vector2.new(-0.13, -1),
		speed = 24,
		lifetime = 0.8,
		size = 4,
		offset = Vector2.new(-7, -8),
		colors = colors,
	})

	return {
		frequency = 0.72,
		step = function(_dt: number, _t: number, _alpha: number) end,
	}
end
