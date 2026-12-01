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
	kit.particles(ctx.back, 6, cloud, function(group: Frame, i: number, life: number, clock: number)
		local side = if i % 2 == 0 then 1 else -1
		group.Position =
			UDim2.fromOffset(side * (66 + i % 3 * 20) + math.sin(clock * 1.1 + i) * 9, 66 - life * 183)
	end, 4.4)
	kit.particles(ctx.front, 6, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 5, 5, if i % 2 == 0 then white else Color3.fromHex("#FFE38A"), 0.36)
	end, function(mote: Frame, i: number, life: number, clock: number)
		local size = 5 * math.sin(life * math.pi)
		mote.Size = UDim2.fromOffset(size, size)
		mote.Position = UDim2.fromOffset(math.sin(i * 2.4 + clock * 0.7) * 70, 45 - life * 116)
	end, 2.8)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local sway = math.sin(clock * 1.1) * 6
			clouds[1].Position = UDim2.fromOffset(-48 + sway, 17 + math.cos(clock * 1.3) * 4)
			clouds[2].Position = UDim2.fromOffset(55 + sway, -39 + math.sin(clock * 1.3) * 4)
		end,
	}
end
