--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local tuft = Kit.bodyAnchor(ctx.body, "CometTail", ctx.front)
	kit.emitter({
		kind = "star",
		burstPhase = 0.42,
		burstEvery = 1,
		burst = 3,
		trickle = 2,
		direction = Vector2.new(-1, 0.15),
		speed = 28,
		gravity = 6,
		lifetime = 0.8,
		size = 4,
		offset = tuft,
		colors = { Color3.fromHex("#FCE7F6"), Color3.fromHex("#DE3CD4"), Color3.fromHex("#9A3FB3") },
		layer = ctx.front,
	})

	return {
		frequency = Kit.astralFrequency,
		step = function() end,
	}
end
