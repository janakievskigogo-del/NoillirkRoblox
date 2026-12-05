--!strict
local Kit = require(script.Parent.Kit)

local AIR = Color3.fromHex("#D4F4F5")
local GOLD = Color3.fromHex("#F2C58B")
local LEAF = Color3.fromHex("#8CC39B")
local FREQUENCY = 1.25
local BURST_PHASE = 0.38

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wakes = {}
	for _, side in { -1, 1 } do
		local wake = kit.group(ctx.back, side * 30, 13)
		local curl = kit.ribbon(wake, 0, 0, 42, 4, 2, AIR, 7)
		table.insert(wakes, { group = wake, curl = curl, side = side })
	end

	kit.emitter({
		kind = "wisp",
		burstPhase = BURST_PHASE,
		burstEvery = 2,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-0.22, 1),
		speed = 63,
		lifetime = 0.72,
		size = 4,
		colors = { AIR, GOLD, LEAF },
		offset = function(serial)
			return Vector2.new(if serial % 2 == 0 then -32 else 32, 16 - ctx.power * 8)
		end,
	})

	return {
		frequency = FREQUENCY,
		step = function(_dt, _clock, _alpha)
			local cycle = ctx.phase * math.pi * 2
			local spread = if ctx.state == "prep" then 0 else ctx.power
			for _, wake in wakes do
				local side = wake.side
				wake.group.Position =
					UDim2.fromOffset(side * (28 + 5 * spread + 7 * ctx.brake), 16 - 6 * spread)
				wake.group.Rotation = (if side < 0 then 145 else 35) + side * (13 * spread - 30 * ctx.brake)
				wake.curl(cycle + side)
			end
		end,
	}
end
