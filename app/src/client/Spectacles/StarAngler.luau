--!strict

local Kit = require(script.Parent.Kit)
local ocean = Color3.fromHex("#7485C4")
local teal = Color3.fromHex("#7DE0E3")
local pearl = Color3.fromHex("#FFF2BB")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local lure = kit.group(ctx.back, 9, -8)
	local arc = {
		Vector2.new(0, 0),
		Vector2.new(6, -18),
		Vector2.new(17, -28),
		Vector2.new(30, -29),
		Vector2.new(39, -21),
		Vector2.new(41, -9),
	}
	for i = 2, #arc do
		kit.link(lure, arc[i - 1], arc[i], ocean, 0.12, 2.5)
	end
	local glow = kit.soft(lure, 41, -8, 23, 23, teal, 0.72)
	kit.soft(lure, 41, -8, 9, 10, pearl, 0.08)
	local clusters = {}
	for _, side in { -1, 1 } do
		local cluster = kit.group(ctx.back, side * 72, -22 - side * 13)
		local dots = {
			Vector2.new(-22, 5),
			Vector2.new(-12, -9),
			Vector2.new(3, -4),
			Vector2.new(17, -16),
			Vector2.new(25, -7),
		}
		for i, p in dots do
			if i > 1 then
				kit.link(cluster, dots[i - 1], p, ocean, 0.45, 1.2)
			end
			local d = if i % 2 == 0 then 5 else 3
			kit.soft(cluster, p.X, p.Y, d, d, if i % 2 == 0 then pearl else teal, 0.33)
		end
		table.insert(clusters, cluster)
	end
	kit.particles(ctx.front, 12, function(parent: Instance, i: number)
		local glint = kit.soft(parent, 0, 0, 2.5, 6 + i % 3 * 2, pearl, 0.34)
		kit.soft(glint, 1.25, 3 + i % 3, 5 + i % 3, 2, teal, 0.38)
		return glint
	end, function(f: Frame, i: number, life: number)
		local angle = i * 2.4
		f.Position = UDim2.fromOffset(
			48 + math.cos(angle) * (70 - life * 61),
			-20 + math.sin(angle) * (52 - life * 44)
		)
		f.Rotation = 18 * math.sin(life * math.pi + i)
	end, 2.65)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			lure.Rotation = math.sin(clock * 1.8) * 6
			local light = (1 + math.sin(clock * 2.6)) / 2
			glow.Size = UDim2.fromOffset(19 + 7 * light, 19 + 7 * light)
			glow.BackgroundTransparency = 0.78 - 0.19 * light
			for i, group in clusters do
				group.Rotation = math.sin(clock * 0.65 + i) * 5
			end
		end,
	}
end
