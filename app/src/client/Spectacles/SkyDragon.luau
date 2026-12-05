--!strict
local Kit = require(script.Parent.Kit)

local jade = Color3.fromHex("#34D399")
local gold = Color3.fromHex("#FDE047")
local light = Color3.fromHex("#A7F3D0")
local FREQUENCY = 1.3

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local ribbons = {}
	for i = 1, 3 do
		local parent = if i == 1 then ctx.front else ctx.back
		local tint = if i % 2 == 0 then gold else jade
		ribbons[i] = Kit.taperedRibbon(parent, 12, { tint }, "DragonRibbon")
	end
	kit.emitter({
		kind = "spark",
		burstPhase = 0.44,
		burstEvery = 1,
		burst = 5,
		trickle = 4,
		direction = Vector2.new(-0.39, -1),
		speed = 61,
		lifetime = 0.76,
		size = 7,
		offset = function(i)
			return Vector2.new((i % 4 - 2) * 18, -2 - i % 3 * 8)
		end,
		colors = { gold, light },
	})
	local function pose(clock: number)
		for i, draw in ribbons do
			local life = (clock * FREQUENCY * 0.45 + (i - 0.5) / #ribbons) % 1
			Kit.risingRibbon(draw, Vector2.new(0, -4), 202 + i * 11, 140, 11 - i * 2, life)
		end
	end
	return {
		frequency = FREQUENCY,
		step = function(_dt, clock)
			pose(clock)
		end,
		rest = function()
			pose(0)
		end,
	}
end
