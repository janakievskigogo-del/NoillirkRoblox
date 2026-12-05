--!strict
local Kit = require(script.Parent.Kit)

local BURST_PHASE = 0.34

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local pink, lilac, glass = Color3.fromHex("#FFB4E1"), Color3.fromHex("#D5ACF3"), Color3.fromHex("#C8EFF5")
	local tentacles = {}
	for k = 1, 6 do
		tentacles[k] =
			kit.taperedRibbon(ctx.back, 7, { glass, if k % 2 == 0 then lilac else pink }, "JellyWake")
	end
	kit.emitter({
		kind = "wisp",
		burstPhase = BURST_PHASE,
		burstEvery = 1,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(0, 1),
		speed = 35,
		lifetime = 0.84,
		size = 5,
		offset = Vector2.new(0, 16),
		colors = { glass, pink, lilac },
	})

	return {
		frequency = 1.55,
		step = function(_dt, t, _alpha)
			local cycle = ctx.phase * math.pi * 2
			local pulse = math.max(0, math.cos(cycle - BURST_PHASE * math.pi * 2)) * ctx.power
			for k, pose in tentacles do
				local x = (-17.5 + (k - 1) * 7) * (1 - pulse * 0.12)
				local length = if k == 2 or k == 5 then 48 else 33 + k % 3 * 3
				local sweep = math.sin(t * 2.8 + k * 0.8) * 4 + (k - 3.5) * 7 * ctx.brake
				pose(function(u)
					local bend = math.sin(cycle + u * math.pi * 2 - k * 0.7) * 4 * u
					return Vector2.new(x + sweep * u + bend, 11 - pulse * 3 + length * u)
				end, if length == 48 then 3 else 2, 0.68)
			end
		end,
		rest = function()
			for k, pose in tentacles do
				local x = -17.5 + (k - 1) * 7
				pose(function(u)
					return Vector2.new(x, 11 + 31 * u)
				end, 2, 0.48)
			end
		end,
	}
end
