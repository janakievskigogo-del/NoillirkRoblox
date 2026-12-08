--!strict
local Kit = require(script.Parent.Kit)

-- Post-answer ascent: a small burst of clover and leaf sparkles falls away below the shell.
return function(kit: Kit.Tools, _ctx: Kit.Context): Kit.Recipe
	local leaf, mint, pale = Color3.fromHex("#4FA848"), Color3.fromHex("#A7DD82"), Color3.fromHex("#DDF2AC")
	kit.emitter({
		kind = "star",
		burstPhase = 0.05,
		burstEvery = 1,
		burst = 4,
		trickle = 1.2,
		direction = Vector2.new(0, 1),
		speed = 38,
		lifetime = 0.95,
		size = 6,
		spread = 0.6,
		gravity = 10,
		offset = Vector2.new(0, 18),
		colors = { leaf, mint, pale },
	})
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.05,
		burstEvery = 1,
		burst = 5,
		trickle = 1.5,
		direction = Vector2.new(0, 1),
		speed = 30,
		lifetime = 0.9,
		size = 3,
		spread = 0.8,
		offset = Vector2.new(0, 16),
		colors = { leaf, mint },
	})

	return {
		frequency = 0.85,
		step = function(_dt: number, _t: number, _alpha: number) end,
	}
end
