--!strict

local Kit = require(script.Parent.Kit)

local ochre = Color3.fromHex("#AE612B")
local gold = Color3.fromHex("#E5A63F")
local amber = Color3.fromHex("#CC8230")
local straw = Color3.fromHex("#FFE3A1")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local primaries, coverts = {}, {}
	for _, side in { -1, 1 } do
		table.insert(
			primaries,
			kit.featherWing(ctx.back, side * 13, -4, side, {
				count = 8,
				length = 104,
				thick = 16,
				spread = 46,
				tilt = -16,
				colors = { gold, amber, ochre },
				tip = ochre,
				tipAlpha = 0.04,
			})
		)
		table.insert(
			coverts,
			kit.featherWing(ctx.back, side * 12, -5, side, {
				count = 5,
				length = 65,
				thick = 14,
				spread = 34,
				tilt = -24,
				colors = { straw, gold },
				tip = amber,
				tipAlpha = 0.06,
			})
		)
	end
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local stroke = math.sin(clock * 1.65)
			local ripple = if ctx.reduceMotion() then 0 else 2.3
			for i, wing in primaries do
				kit.flapWing(wing, clock, stroke * 11, ripple)
				kit.flapWing(coverts[i], clock, stroke * 9, ripple * 0.4)
			end
		end,
	}
end
