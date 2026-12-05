--!strict

local Kit = require(script.Parent.Kit)
local gold = Color3.fromHex("#FFCD58")
local tangerine = Color3.fromHex("#EE9942")
local vermilion = Color3.fromHex("#DE5C47")
local cream = Color3.fromHex("#FFF0BA")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local tail = kit.group(ctx.back, -8, 7)
	tail.Rotation = 163
	local body = kit.ribbon(tail, 0, 0, 66, 8, 12, gold, 10)
	local scales = kit.ribbon(tail, 0, 0, 60, 8, 4, vermilion, 9)
	local currents = {}
	for i = 1, 3 do
		local root = kit.group(ctx.back, -96, i * 8 - 5)
		root.Rotation = -12
		currents[i] = kit.ribbon(
			root,
			0,
			0,
			165 - i * 7,
			9 + i * 2,
			1.5 + i * 0.4,
			if i == 2 then cream else tangerine,
			12
		)
	end
	kit.emitter({
		kind = "ember",
		burstPhase = 0.47,
		burstEvery = 1,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-1, 0.28),
		speed = 57,
		lifetime = 0.87,
		size = 5,
		offset = Vector2.new(-34, 12),
		colors = { gold, tangerine, cream },
	})

	return {
		frequency = 1.21,
		step = function(_dt: number, _clock: number, _alpha: number)
			local swim = ctx.phase * math.pi * 2
			body(swim)
			scales(swim)
			tail.Rotation = 163 + math.sin(swim) * (4 + 8 * ctx.power) - 28 * ctx.brake
			tail.Position = UDim2.fromOffset(-8, 7 + 8 * ctx.brake + 3 * ctx.prep)
			for i, current in currents do
				current(-swim + i * 1.65 + ctx.brake * i)
			end
		end,
	}
end
