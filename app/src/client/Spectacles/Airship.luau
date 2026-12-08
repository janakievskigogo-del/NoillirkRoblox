--!strict

local Kit = require(script.Parent.Kit)

local BURST_PHASE = 0.32

local white = Color3.fromHex("#FFFFFF")
local mist = Color3.fromHex("#E6F2FF")

return function(kit: Kit.Tools, ctx: Kit.Context)
	-- No basket or ropes: the airship is just its balloon and brass hull. Small outlined puffs trail behind it.
	kit.emitter({
		kind = "cloud",
		burstPhase = BURST_PHASE,
		burstEvery = 1,
		burst = 2,
		trickle = 2.4,
		direction = Vector2.new(-1, 0.35),
		speed = 52,
		lifetime = 1.05,
		size = 9,
		spread = 0.2,
		gravity = 10,
		offset = Vector2.new(-26, 12),
		colors = { white, mist },
	})

	return {
		frequency = 2.15,
		step = function(_dt: number, _clock: number, _alpha: number) end,
	}
end
