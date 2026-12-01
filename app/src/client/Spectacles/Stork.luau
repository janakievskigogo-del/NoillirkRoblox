--!strict

local Kit = require(script.Parent.Kit)

local ivory = Color3.fromHex("#FFF8E8")
local white = Color3.fromHex("#FFFFFF")
local shadow = Color3.fromHex("#DBDDEA")
local charcoal = Color3.fromHex("#27283C")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local tips, shoulders = {}, {}
	for _, side in { -1, 1 } do
		table.insert(
			tips,
			kit.featherWing(ctx.back, side * 12, -5, side, {
				count = 6,
				length = 120,
				thick = 12,
				spread = 23,
				tilt = -11,
				colors = { ivory, shadow },
				tip = charcoal,
				tipAlpha = 0.03,
			})
		)
		table.insert(
			shoulders,
			kit.featherWing(ctx.back, side * 9, -6, side, {
				count = 5,
				length = 83,
				thick = 13,
				spread = 21,
				tilt = -13,
				colors = { white, ivory },
				tip = shadow,
				tipAlpha = 0.04,
			})
		)
	end
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local bank = 3.5 * math.sin(clock * 0.9)
			local glide = 2.8 * math.sin(clock * 1.5)
			local ripple = if ctx.reduceMotion() then 0 else 0.8
			for i, wing in tips do
				local angle = glide + wing.side * bank
				kit.flapWing(wing, clock, angle, ripple)
				kit.flapWing(shoulders[i], clock, angle, ripple * 0.3)
			end
		end,
	}
end
