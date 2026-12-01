--!strict

local Kit = require(script.Parent.Kit)
local azure = Color3.fromHex("#26CEE4")
local ice = Color3.fromHex("#B9FCFF")
local gold = Color3.fromHex("#FFCA62")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local fire = kit.group(ctx.back, 8, 13)
	fire.Rotation = 160
	local plume = kit.ribbon(fire, 0, 0, 127, 8, 10, azure, 15)
	local core = kit.ribbon(fire, 0, 0, 92, 8, 4, ice, 13)
	local sparks = kit.ribbon(fire, 6, -6, 100, 6, 2.5, gold, 12)
	local head = kit.soft(ctx.back, 8, 16, 44, 19, azure, 0.50)
	head.Rotation = -18
	kit.soft(head, 22, 9, 23, 9, ice, 0.38)
	kit.particles(ctx.back, 14, function(parent: Instance, i: number)
		local color = if i % 3 == 0 then gold else ice
		local shard = kit.soft(parent, 0, 0, 11 - i % 4, 3, color, 0.32)
		if i % 3 == 0 then
			kit.soft(shard, 4, 1.5, 2, 8, gold, 0.35)
		end
		return shard
	end, function(f: Frame, i: number, life: number)
		f.Position = UDim2.fromOffset(
			8 - life * (95 + i % 5 * 12),
			16 + life * (18 + i % 4 * 9) + math.sin(life * 6 + i) * 5
		)
		f.Rotation = -20 + math.sin(i + life * 4) * 17
		f.BackgroundTransparency = 1 - 0.72 * math.sin(life * math.pi)
	end, 1.45)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local burn = clock * 3
			plume(burn)
			core(burn)
			sparks(burn + 0.6)
			head.Size = UDim2.fromOffset(43 + math.sin(burn) * 4, 19 + math.cos(burn) * 2)
		end,
	}
end
