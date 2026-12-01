--!strict

local Kit = require(script.Parent.Kit)
local navy = Color3.fromHex("#395890")
local blue = Color3.fromHex("#6185CC")
local foam = Color3.fromHex("#C8E7FA")
local pearl = Color3.fromHex("#F4F8FF")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local peduncle = kit.group(ctx.back, -17, 1)
	kit.soft(peduncle, -20, 3, 47, 14, navy, 0).Rotation = -8
	local flukes = kit.group(peduncle, -42, 4)
	kit.soft(flukes, -11, -7, 36, 12, blue, 0.03).Rotation = 29
	kit.soft(flukes, -10, 8, 31, 10, navy, 0.03).Rotation = -29
	local billows = {}
	for i = 1, 5 do
		local w = 17 + i * 4
		billows[i] = kit.soft(ctx.back, 0, 0, w, w * 0.47, foam, 0.57 + i * 0.05)
	end
	kit.particles(ctx.back, 15, function(parent: Instance, i: number)
		if i % 3 == 0 then
			local star = kit.soft(parent, 0, 0, 2, 8, pearl, 0.34)
			kit.soft(star, 1, 4, 7, 2, pearl, 0.37)
			return star
		end
		return kit.soft(parent, 0, 0, 15, 8, foam, 0.67)
	end, function(f: Frame, i: number, life: number)
		f.Position =
			UDim2.fromOffset(-40 - life * 94, 4 + i % 5 * 4 + math.sin(life * 5.4 + i) * (7 + life * 7))
		if i % 3 ~= 0 then
			f.Size = UDim2.fromOffset(12 + life * 22, 5 + life * 12)
			f.BackgroundTransparency = 1 - 0.36 * math.sin(life * math.pi)
		end
	end, 2.45)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local beat = clock * 1.65
			peduncle.Rotation = math.sin(beat) * 11
			flukes.Rotation = math.sin(beat - 0.75) * 17
			for i, cloud in billows do
				cloud.Position = UDim2.fromOffset(-28 - i * 15, 13 + math.sin(beat - i * 0.8) * (2 + i))
			end
		end,
	}
end
