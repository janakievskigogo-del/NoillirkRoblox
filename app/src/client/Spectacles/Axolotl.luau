--!strict

local Kit = require(script.Parent.Kit)

local aqua = Color3.fromHex("#8DE8F5")
local pearl = Color3.fromHex("#FFF3FB")
local pink = Color3.fromHex("#F694BD")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wakes = {}
	for i = 1, 3 do
		local ring = kit.ring(ctx.back, 0, 0, 75, 16, if i == 2 then pink else aqua, 1.6, 0.32)
		wakes[i] = { ring = ring, stroke = ring:FindFirstChildOfClass("UIStroke") }
	end
	kit.particles(ctx.front, 14, function(parent: Instance, i: number)
		if i % 3 == 0 then
			local glint = kit.soft(parent, 0, 0, 3, 9, pearl, 0.34)
			kit.soft(glint, 1.5, 4.5, 7, 2, pearl, 0.34)
			return glint
		end
		local d = 5 + i % 4 * 2
		return kit.ring(parent, 0, 0, d, d, pink:Lerp(pearl, i % 4 / 5), 1.4, 0.17)
	end, function(f: Frame, i: number, life: number, clock: number)
		local side = if i % 2 == 0 then 1 else -1
		f.Position = UDim2.fromOffset(
			side * (20 + i % 5 * 11) + math.sin(life * 6 + i) * 8,
			44 - life * (77 + i % 4 * 15)
		)
		f.Rotation = math.sin(clock * 1.4 + i) * 12
	end, 2.2)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			for i, wake in wakes do
				local phase = (clock * 0.42 + (i - 0.5) / 3) % 1
				wake.ring.Position = UDim2.fromOffset(math.sin(clock * 1.8 - phase * 3) * 6, 4 + phase * 44)
				wake.ring.Size = UDim2.fromOffset(48 + phase * 105, 10 + phase * 20)
				wake.ring.Rotation = -6
				if wake.stroke then
					wake.stroke.Transparency = 1 - 0.65 * math.sin(phase * math.pi)
				end
			end
		end,
	}
end
