--!strict

local Kit = require(script.Parent.Kit)

local iris = { Color3.fromHex("#93F2F2"), Color3.fromHex("#BEA0FF"), Color3.fromHex("#FFB1D9") }
local pearl = Color3.fromHex("#EEF5FF")

local function feather(kit: Kit.Tools, parent: Instance, index: number)
	local tint = iris[(index - 1) % #iris + 1]
	local shard = kit.group(parent, 0, 0)
	local facet = kit.soft(shard, -1.5, 1, 7, 19, tint, 0.12)
	facet.Rotation = 14
	kit.gradient(facet, tint, iris[index % #iris + 1], 94)
	kit.soft(shard, 1.5, -2, 3, 15, tint:Lerp(pearl, 0.65), 0.32).Rotation = 22
	return shard
end

return function(kit: Kit.Tools, ctx: Kit.Context)
	local feathers, eyes, winds, wings = {}, {}, {}, {} :: { Kit.Wing }
	for _, side in { -1, 1 } do
		wings[#wings + 1] = kit.featherWing(ctx.back, side * 8, 3, side, {
			count = 5,
			length = 57,
			thick = 9,
			spread = 40,
			tilt = -24,
			colors = iris,
			tip = pearl,
			alpha = 0.16,
			tipAlpha = 0.4,
		})
		table.insert(eyes, kit.soft(ctx.front, -1.5 + side * 3, -1.5, 5, 4, iris[1], 0.48))
		for k = 1, 3 do
			table.insert(feathers, { frame = feather(kit, ctx.back, k), k = k, side = side })
		end
		local wind = kit.ring(ctx.back, side * 9, 10, 102, 24, iris[if side == 1 then 1 else 2], 1.2, 0.5)
		wind.Rotation = -side * 12
		table.insert(winds, wind)
	end
	kit.particles(ctx.back, 8, function(parent: Instance, i: number)
		return feather(kit, parent, i)
	end, function(f: Frame, i: number, life: number)
		local side = if i % 2 == 0 then 1 else -1
		f.Position = UDim2.fromOffset(side * (47 + life * 35 + math.sin(life * 5 + i) * 12), -46 + life * 89)
		f.Rotation = side * (23 + math.sin(life * 5 + i) * 39)
	end, 2.75)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			for _, wing in wings do
				kit.flapWing(wing, clock, math.sin(clock * 1.8) * 5, if ctx.reduceMotion() then 0 else 1.5)
			end
			for _, p in feathers do
				local wave = math.sin(clock * 1.8 - p.k * 0.7)
				p.frame.Position = UDim2.fromOffset(p.side * (24 + 11 * p.k), -6 - p.k * 6 + wave * 3)
				p.frame.Rotation = p.side * (25 + p.k * 8 + wave * 7)
			end
			for i, wind in winds do
				wind.Size = UDim2.fromOffset(101 + 13 * math.sin(clock * 1.2 + i), 21 + 4 * i)
			end
			for _, eye in eyes do
				eye.BackgroundTransparency = 0.5 - 0.12 * math.sin(clock * 2)
			end
		end,
	}
end
