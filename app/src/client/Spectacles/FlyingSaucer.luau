--!strict

local Kit = require(script.Parent.Kit)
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
	kit.particles(ctx.back, 12, function(parent: Instance, i: number)
		local spark = kit.soft(parent, 0, 0, 2, 7, if i % 2 == 0 then cyan else pearl, 0.34)
		kit.soft(spark, 1, 3.5, 5, 2, pearl, 0.44)
		return spark
	end, function(f: Frame, i: number, life: number)
		local side = if i % 2 == 0 then 1 else -1
		f.Position = UDim2.fromOffset(side * (18 + life * (23 + i % 3 * 12)), 7 + life * (43 + i % 4 * 7))
		f.Rotation = side * life * 55
	end, 1.4)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			disc.Rotation = math.sin(clock * 1.6) * 7
			for i, lamp in lights do
				local angle = clock * 2 + i * math.pi * 2 / #lights
				lamp.Position = UDim2.fromOffset(math.cos(angle) * 41, math.sin(angle) * 4)
				lamp.BackgroundTransparency = 0.45 - 0.24 * math.sin(angle)
			end
			for i, wave in rings do
				local phase = (clock * 0.53 + (i - 0.5) / #rings) % 1
				wave.ring.Position = UDim2.fromOffset(math.sin(clock * 1.6) * phase * 8, 9 + 58 * phase)
				wave.ring.Size = UDim2.fromOffset(22 + phase * 57, 5 + phase * 11)
				if wave.stroke then
					wave.stroke.Transparency = 1 - 0.65 * math.sin(phase * math.pi)
				end
			end
		end,
	}
end
