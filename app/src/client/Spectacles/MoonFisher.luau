--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local moonlight = Color3.fromHex("#FFE38A")
	local starlight = Color3.fromHex("#FFF6C2")
	local dusk = Color3.fromHex("#AABFFF")
	kit.soft(ctx.back, -70, -70, 64, 64, moonlight, 0.85)
	local moon = kit.crescent(ctx.back, -70, -70, 38, moonlight)
	local stars = {}
	for _, origin in { Vector2.new(48, -89), Vector2.new(-108, -4) } do
		local last = origin
		local junction = origin + Vector2.new(18, 14)
		for k, offset in
			{
				Vector2.zero,
				Vector2.new(18, 14),
				Vector2.new(40, 8),
				Vector2.new(25, 32),
				Vector2.new(53, 39),
			}
		do
			local point = origin + offset
			if k > 1 then
				kit.link(ctx.back, if k == 4 then junction else last, point, dusk, 0.49, 1)
			end
			table.insert(stars, kit.soft(ctx.back, point.X, point.Y, 5, 5, starlight, 0.32))
			last = point
		end
	end
	local dots = {}
	for i = 1, 14 do
		dots[i] = kit.soft(ctx.front, 0, 0, 2, 2, dusk, 0.35)
	end
	local lure = kit.group(ctx.front, 75, 28)
	kit.soft(lure, 0, 0, 19, 19, moonlight, 0.77)
	kit.soft(lure, 0, 0, 4, 14, starlight, 0.32)
	kit.soft(lure, 0, 0, 12, 4, starlight, 0.32)
	kit.particles(ctx.back, 14, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 5, 5, if i % 2 == 0 then dusk else starlight, 0.38)
	end, function(spark: Frame, i: number, life: number, clock: number)
		local angle = i * 2.4 + clock * 0.38
		local radius = 45 + i % 5 * 20
		spark.Position =
			UDim2.fromOffset(math.cos(angle) * radius, -31 + math.sin(angle) * radius * 0.58 - life * 23)
		local size = (3 + i % 4) * math.sin(life * math.pi)
		spark.Size = UDim2.fromOffset(size, size)
	end, 2.2)

	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local angle = math.rad(math.sin(clock * 1.2) * 5 + math.sin(clock * 3) * 9)
			local tipX = 9 + 27 * math.cos(angle) + 26 * math.sin(angle)
			local tipY = 27 * math.sin(angle) - 26 * math.cos(angle)
			local castX, castY = 42 + math.sin(clock * 1.3) * 20, 56 + math.cos(clock * 1.7) * 10
			for i, dot in dots do
				local u = i / #dots
				dot.Position =
					UDim2.fromOffset(tipX + castX * u, tipY + castY * u + math.sin(u * math.pi) * 11)
			end
			lure.Position = UDim2.fromOffset(tipX + castX, tipY + castY)
			lure.Rotation = math.sin(clock * 1.5) * 17
			moon.Rotation = math.sin(clock * 0.8) * 8
			for i, star in stars do
				local size = 5 + math.sin(clock * 2.4 + i * 1.4) * 1.6
				star.Size = UDim2.fromOffset(size, size)
			end
		end,
	}
end
