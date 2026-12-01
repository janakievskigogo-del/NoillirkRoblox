--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local scarlet = Color3.fromHex("#E31B3D")
	local crimson = Color3.fromHex("#BE1834")
	local shine = Color3.fromHex("#FFBEC9")
	local thread = Color3.fromHex("#804953")
	local cloudWhite = Color3.fromHex("#FFF9F5")

	local function balloon(parent: Instance, i: number): Frame
		local size = 13 + i % 4 * 3
		local body = kit.soft(parent, 0, 0, size, size * 1.25, if i % 2 == 0 then crimson else scarlet, 0.06)
		kit.soft(body, size * 0.31, size * 0.32, size * 0.24, size * 0.35, shine, 0.38).Rotation = 30
		kit.soft(body, size * 0.51, size * 1.27, 4, 3, crimson, 0.14)
		kit.link(
			body,
			Vector2.new(size * 0.51, size * 1.34),
			Vector2.new(size * 0.6, size * 2.03),
			thread,
			0.4
		)
		return body
	end
	local clusters = {}
	for _, side in { -1, 1 } do
		local group = kit.group(ctx.back, side * 86, -44)
		for k, offset in { Vector2.new(-13, -7), Vector2.new(10, -17), Vector2.new(1, 4) } do
			local body = balloon(group, k)
			body.Position = UDim2.fromOffset(offset.X, offset.Y)
			body.Rotation = (k - 2) * 9
		end
		table.insert(clusters, group)
		local cloud = kit.group(ctx.back, side * 108, 31)
		kit.soft(cloud, -14, 0, 32, 15, cloudWhite, 0.53)
		kit.soft(cloud, 0, -4, 35, 23, cloudWhite, 0.49)
		kit.soft(cloud, 16, 0, 30, 16, cloudWhite, 0.52)
	end
	kit.particles(ctx.back, 7, balloon, function(body: Frame, i: number, life: number, clock: number)
		local side = if i % 2 == 0 then -1 else 1
		body.Position =
			UDim2.fromOffset(side * (53 + i % 4 * 22) + math.sin(clock * 1.6 + i) * 8, 45 - life * 211)
		body.Rotation = math.sin(clock * 1.4 + i) * 8
	end, 3.6)
	local colors = { Color3.fromHex("#FFD15A"), cloudWhite, shine, Color3.fromHex("#5CE1E6") }
	kit.particles(ctx.front, 12, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 5, 3, colors[i % #colors + 1], 0.35)
	end, function(flake: Frame, i: number, life: number, clock: number)
		local angle = i * 2.4
		local reach = 1 - (1 - life) ^ 3
		flake.Position = UDim2.fromOffset(
			math.cos(angle) * reach * 99,
			-43 + math.sin(angle) * reach * 35 + life * life * 77
		)
		flake.Rotation = i * 40 + clock * 125
		flake.Size = UDim2.fromOffset(6 * math.sin(life * math.pi), 3 * math.sin(life * math.pi))
	end, 1.65)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			for i, cluster in clusters do
				local side = if i == 1 then -1 else 1
				cluster.Position = UDim2.fromOffset(
					side * 86 + math.sin(clock * 1.2 + i) * 5,
					-44 + math.sin(clock * 1.7 + i) * 6
				)
				cluster.Rotation = math.sin(clock + i) * 6
			end
		end,
	}
end
