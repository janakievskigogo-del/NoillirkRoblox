--!strict
local Kit = require(script.Parent.Kit)

local BURST_PHASE = 0.34

return function(kit: Kit.Tools, ctx: Kit.Context)
	local blush, shell, glass =
		Color3.fromHex("#FFAFC6"), Color3.fromHex("#D96385"), Color3.fromHex("#C1F6F5")
	local tail = kit.group(ctx.back, -13, 7)
	local joints = {}
	local parent = tail
	for i = 1, 4 do
		local pivot = kit.group(parent, if i == 1 then 0 else -7, 0)
		kit.soft(pivot, -4, 0, 13 - i, 10 - i, if i % 2 == 0 then shell else blush, 0.23)
		table.insert(joints, pivot)
		parent = pivot
	end
	for i = -1, 1 do
		local fin = kit.soft(parent, -6, i * 4, 14, 6, blush, 0.35)
		fin.Rotation = -i * 27
	end
	kit.emitter({
		kind = "spark",
		burstPhase = BURST_PHASE,
		burstEvery = 2,
		burst = 3,
		trickle = 0,
		direction = Vector2.new(-0.9, 0.55),
		speed = 41,
		lifetime = 0.63,
		size = 3,
		offset = Vector2.new(-26, 16),
		colors = { glass, blush },
	})

	return {
		frequency = 1.55,
		step = function(_dt: number, t: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			local flick = math.max(0, math.cos(cycle - BURST_PHASE * math.pi * 2)) ^ 3 * ctx.power
			tail.Position = UDim2.fromOffset(-13, 7 + math.sin(t * 3) * 2 + 4 * ctx.prep - 3 * ctx.brake)
			for i, joint in joints do
				joint.Rotation = 9
					+ i * 2
					+ math.sin(cycle - i * 0.45) * 6 * ctx.power
					- flick * (5 + i)
					+ ctx.brake * (9 + i * 3)
			end
		end,
	}
end
