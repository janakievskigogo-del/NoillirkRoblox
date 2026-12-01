--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local amber = Color3.fromHex("#FFB347")
	local gold = Color3.fromHex("#FFE799")
	local violet = Color3.fromHex("#A882FF")
	local plane = kit.group(ctx.back, 0, -22)
	kit.soft(plane, 0, 0, 238, 64, Color3.fromHex("#FF6B2B"), 0.68)
	local disk = kit.soft(plane, 0, 0, 196, 43, amber, 0.24)
	kit.gradient(disk, Color3.fromHex("#BD361F"), gold, 102)
	kit.ring(plane, 0, 0, 207, 46, gold, 3, 0.18)
	kit.ring(plane, 0, 0, 232, 53, amber, 1.5, 0.46)
	local currents = {}
	for i = 1, 12 do
		currents[i] = kit.soft(plane, 0, 0, 34, 3, if i % 3 == 0 then amber else gold, 0.37)
	end
	local horizon = kit.soft(ctx.back, 0, -22, 85, 85, Color3.fromHex("#100D21"), 0.04)
	kit.ring(horizon, 42.5, 42.5, 87, 87, amber, 2, 0.26)
	local rim = kit.group(ctx.back, 0, -22)
	kit.soft(rim, 0, 10, 167, 7, gold, 0.38)
	local lenses = {
		kit.ring(ctx.back, 0, -22, 134, 104, gold, 1.5, 0.46),
		kit.ring(ctx.back, 0, -22, 155, 95, violet, 1, 0.54),
	}

	kit.particles(ctx.back, 19, function(parent: Instance, i: number)
		local tint = if i % 3 == 0 then violet else gold
		return kit.soft(parent, 0, 0, 7, 3, tint, 0.32)
	end, function(star: Frame, i: number, life: number, clock: number)
		local radius = 177 - life * 141
		local angle = i * 2.4 + clock * 0.48 + life * life * 7
		local x, y = math.cos(angle) * radius, math.sin(angle) * radius * 0.33
		star.Position = UDim2.fromOffset(x, -22 + y - x * 0.19)
		star.Rotation = math.deg(math.atan2(math.cos(angle) * 0.33, -math.sin(angle))) - 11
		local size = (4 + life * 5) * math.sin(life * math.pi)
		star.Size = UDim2.fromOffset(size, size * (0.75 - life * 0.4))
	end, 2.65)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			plane.Rotation = -14 + math.sin(clock * 1.4) * 4
			rim.Rotation = plane.Rotation
			for i, current in currents do
				local orbit = clock * (1.1 + i % 3 * 0.14) + i * math.pi * 2 / #currents
				local x, y = math.cos(orbit), math.sin(orbit)
				local radius = 91 + i % 3 * 8
				current.Position = UDim2.fromOffset(radius * x, 24 * y)
				current.Rotation = math.deg(math.atan2(24 * x, -radius * y))
				current.Size = UDim2.fromOffset(15 + 20 * math.abs(y), 2 + i % 3)
				current.BackgroundTransparency = 0.51 - y * 0.2
			end
			for i, lens in lenses do
				local wave = math.sin(clock * 1.8 + i)
				lens.Rotation = plane.Rotation + (i - 1) * 27 + wave * 4
				lens.Size = UDim2.fromOffset(110 + i * 24 + wave * 7, 91 + (1 - i) * 11 + wave * 8)
			end
		end,
	}
end
