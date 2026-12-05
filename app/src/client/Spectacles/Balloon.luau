--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local mist = Color3.fromHex("#E3F4FF")
	local white = Color3.fromHex("#FFFFFF")
	local function cloud(parent: Instance, i: number): Frame
		local scale = 0.7 + i % 3 * 0.22
		local group = kit.group(parent, 0, 0)
		for _, puff in { { -10, 2, 20 }, { 2, -3, 24 }, { 13, 3, 18 } } do
			kit.soft(
				group,
				puff[1] * scale,
				puff[2] * scale,
				puff[3] * scale,
				puff[3] * 0.7 * scale,
				if i % 2 == 0 then white else mist,
				0.42
			)
		end
		return group
	end
	local clouds = { cloud(ctx.back, 1), cloud(ctx.back, 2) }
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.51,
		burstEvery = 2,
		burst = 3,
		trickle = 0,
		direction = Vector2.new(0.15, 1),
		speed = 23,
		lifetime = 0.75,
		size = 4,
		offset = Vector2.new(2, 9),
		colors = { white, mist },
	})

	return {
		frequency = 0.65,
		step = function(_dt: number, clock: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			local sway = math.sin(cycle) * (3 + 8 * ctx.power)
			local float = 8 * ctx.power - 9 * ctx.brake
			clouds[1].Position = UDim2.fromOffset(-48 + sway, 17 + math.cos(clock * 1.3) * 4 + float)
			clouds[2].Position = UDim2.fromOffset(55 + sway, -39 + math.sin(clock * 1.3) * 4 + float * 1.6)
		end,
	}
end
