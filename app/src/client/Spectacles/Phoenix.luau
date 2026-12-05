--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local body = kit.bodyAnchor(ctx.body, ctx.body or "StageBody", ctx.front, Vector2.zero)
	local left = kit.bodyAnchor(ctx.body, "LeftWingOuter", ctx.front, Vector2.new(-24, -38))
	local right = kit.bodyAnchor(ctx.body, "RightWingOuter", ctx.front, Vector2.new(24, -38))
	local origins: { Vector2 } = {}
	local lifetime = 0.86
	kit.particles(
		ctx.front,
		16,
		Kit.ember,
		function(frame, i, life)
			local speed = 42 + 35 * ((i * 0.618) % 1)
			local size = 4 + 5 * ((i * 0.382) % 1)
			Kit.poseEmber(frame, origins[i], life, life * lifetime, i * 2.4, speed, size, i % 3 ~= 0)
		end,
		lifetime,
		function(i)
			if i % 3 == 0 then
				origins[i] = body() + Vector2.new(i % 7 - 3, 48)
			elseif ctx.body then
				origins[i] = if i % 2 == 0 then left() else right()
			else
				origins[i] = Vector2.new(if i % 2 == 0 then -48 else 48, -47)
			end
		end
	)
	return {
		frequency = 1.8,
		step = function() end,
	}
end
