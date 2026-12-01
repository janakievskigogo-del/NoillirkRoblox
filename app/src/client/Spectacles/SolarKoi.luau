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
	kit.particles(ctx.front, 11, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 3 + i % 3, 3 + i % 3, if i % 2 == 0 then gold else cream, 0.34)
	end, function(f: Frame, i: number, life: number)
		f.Position =
			UDim2.fromOffset(-23 - life * (51 + i % 4 * 13), 14 + math.sin(life * 6 + i) * (5 + life * 13))
		f.BackgroundTransparency = 1 - 0.77 * math.sin(math.pi * life)
	end, 1.75)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local swim = clock * 2.5
			body(swim)
			scales(swim)
			tail.Rotation = 163 + math.sin(swim) * 5
			for i, current in currents do
				current(-swim * 0.65 + i * 1.65)
			end
		end,
	}
end
