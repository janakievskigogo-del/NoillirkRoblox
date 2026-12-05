--!strict

local Kit = require(script.Parent.Kit)

local BURST_PHASE = 0.31
local violet = Color3.fromHex("#A799F0")
local frost = Color3.fromHex("#E8F7FF")
local yellow = Color3.fromHex("#FBE786")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local light = kit.soft(ctx.back, 0, -2, 78, 44, violet, 0.73)
	local bolts, currents = {}, {}
	for _, side in { -1, 1 } do
		local root = kit.group(ctx.back, side * 14, 7)
		local points = {
			Vector2.new(0, 0),
			Vector2.new(side * 16, 13),
			Vector2.new(side * 8, 16),
			Vector2.new(side * 29, 36),
			Vector2.new(side * 24, 25),
			Vector2.new(side * 41, 34),
		}
		kit.bolt(root, points, violet, 4)
		kit.bolt(root, points, yellow, 1.6)
		table.insert(bolts, root)
		local gust = kit.group(ctx.back, -70, side * 19)
		gust.Rotation = -9
		table.insert(currents, kit.ribbon(gust, 0, 0, 130, 6, 1.8, frost, 8))
	end
	kit.emitter({
		kind = "spark",
		burstPhase = BURST_PHASE,
		burstEvery = 1,
		burst = 5,
		trickle = 1,
		direction = Vector2.new(0, 1),
		speed = 68,
		lifetime = 0.78,
		size = 5,
		offset = function(serial)
			return Vector2.new(if serial % 2 == 0 then -17 else 17, 12)
		end,
		colors = { violet, frost, yellow },
	})

	return {
		frequency = 1.38,
		step = function(_dt: number, clock: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			-- Local sheet lightning brightens gently, with a longer pause between strikes.
			local charge = math.max(0, math.cos(cycle - BURST_PHASE * math.pi * 2)) ^ 4 * ctx.power
			light.BackgroundTransparency = 0.81 - charge * 0.23 - 0.15 * ctx.brake
			light.Size = UDim2.fromOffset(75 + charge * 9 + 18 * ctx.brake, 41 + charge * 5 - 8 * ctx.brake)
			for i, bolt in bolts do
				bolt.Visible = ctx.reduceMotion()
					or (ctx.state == "stop" and i == 1)
					or (
						ctx.power > 0.18
						and math.cos(cycle - BURST_PHASE * math.pi * 2 + (i - 1) * 1.6) > 0.15
					)
				bolt.Rotation = (i * 2 - 3) * (math.sin(clock * 4.1) * 5 + 24 * ctx.brake)
				currents[i](clock * 2.2 + i * 2)
			end
		end,
	}
end
