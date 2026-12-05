--!strict
local Kit = require(script.Parent.Kit)

local CYAN = Color3.fromHex("#A5F3FC")
local WHITE = Color3.fromHex("#FFFFFF")

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local wakes = {}
	for _, side in { -1, 1 } do
		local name = if side < 0 then "LeftWingTip" else "RightWingTip"
		local layer = kit.group(ctx.back, 0, 0)
		local draw = Kit.taperedRibbon(layer, 8, { CYAN, WHITE, CYAN }, "Jetstream")
		local line = Kit.taperedRibbon(layer, 4, { WHITE, CYAN }, "FlightLine")
		local anchor = kit.bodyAnchor(ctx.body, name, ctx.back, Vector2.zero)
		wakes[side] = { draw = draw, line = line, anchor = anchor }
	end

	local clock = 0
	return {
		fullSpeed = true,
		frequency = 1.43,
		step = function(_dt, time)
			clock = time
		end,
		rest = function()
			clock = 0
		end,
		afterBody = function(_phase, _alpha)
			for side, wake in wakes do
				local origin = wake.anchor()
				local function point(u: number): Vector2
					local ripple = math.sin(clock * 5 - u * 7 + side) * 6 * u
					return origin + Vector2.new((-19 + side * 13) * u, 70 * u + ripple)
				end
				wake.draw(point, 5, 0.88)
				wake.line(function(u)
					return point(u * 0.8 + 0.07) + Vector2.new(side * 6, 0)
				end, 1.5, 0.72)
			end
		end,
	}
end
