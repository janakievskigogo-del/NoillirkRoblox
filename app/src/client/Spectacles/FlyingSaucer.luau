--!strict

local Kit = require(script.Parent.Kit)

local BURST_PHASE = 0.29
local cyan = Color3.fromHex("#64F4EE")
local pearl = Color3.fromHex("#DBFFF8")
local violet = Color3.fromHex("#AA99EB")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local disc = kit.group(ctx.back, 0, 0)
	kit.soft(disc, 0, 2, 83, 14, violet, 0.22)
	kit.soft(disc, 0, 0, 90, 7, cyan, 0.45)
	local lights, rings = {}, {}
	for i = 1, 7 do
		lights[i] = kit.soft(disc, 0, 0, 4, 3, pearl, 0.35)
	end
	for i = 1, 4 do
		local ring = kit.ring(ctx.back, 0, 0, 1, 1, cyan, 1.6, 0.25)
		rings[i] = { ring = ring, stroke = ring:FindFirstChildOfClass("UIStroke") }
	end
	kit.emitter({
		kind = "spark",
		burstPhase = BURST_PHASE,
		burstEvery = 1,
		burst = 5,
		trickle = 2,
		direction = Vector2.new(0, 1),
		speed = 94,
		lifetime = 0.72,
		size = 5,
		offset = Vector2.new(0, 12),
		colors = { cyan, pearl, violet },
	})

	return {
		frequency = 1.95,
		step = function(_dt: number, clock: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			local throttle = math.max(0, math.cos(cycle - BURST_PHASE * math.pi * 2)) * ctx.power
			disc.Rotation = math.sin(clock * 1.6) * 7 + 14 * ctx.brake
			for i, lamp in lights do
				local angle = clock * 2 + i * math.pi * 2 / #lights
				lamp.Position = UDim2.fromOffset(math.cos(angle) * 41, math.sin(angle) * (4 + 4 * ctx.brake))
				lamp.BackgroundTransparency = 0.45 - 0.24 * math.sin(angle)
			end
			for i, wave in rings do
				local phase = (ctx.phase + (i - 0.5) / #rings) % 1
				wave.ring.Position = UDim2.fromOffset(math.sin(clock * 1.6) * phase * 8, 9 + 58 * phase)
				wave.ring.Size =
					UDim2.fromOffset(22 + phase * (57 + 20 * throttle) + 42 * ctx.brake, 5 + phase * 11)
				if wave.stroke then
					wave.stroke.Transparency = 1
						- (0.3 + 0.35 * ctx.power + 0.35 * ctx.brake) * math.sin(phase * math.pi)
				end
			end
		end,
	}
end
