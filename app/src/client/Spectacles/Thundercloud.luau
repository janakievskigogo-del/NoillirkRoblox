--!strict

local Kit = require(script.Parent.Kit)
local violet = Color3.fromHex("#A799F0")
local frost = Color3.fromHex("#E8F7FF")
local yellow = Color3.fromHex("#FBE786")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local light = kit.soft(ctx.back, 0, -2, 78, 44, violet, 0.73)
	local bolts, currents = {}, {}
	for _, side in { -1, 1 } do
		local root = kit.group(ctx.back, side * 14, 7)
		local points = {
			Vector2.new(0, 0),
			Vector2.new(side * 16, 13),
			Vector2.new(side * 8, 16),
			Vector2.new(side * 29, 36),
			Vector2.new(side * 24, 25),
			Vector2.new(side * 41, 34),
		}
		kit.bolt(root, points, violet, 4)
		kit.bolt(root, points, yellow, 1.6)
		table.insert(bolts, root)
		local gust = kit.group(ctx.back, -70, side * 19)
		gust.Rotation = -9
		table.insert(currents, kit.ribbon(gust, 0, 0, 130, 6, 1.8, frost, 8))
	end
	kit.particles(ctx.back, 7, function(parent: Instance, _i: number)
		return kit.soft(parent, 0, 0, 12, 2, violet, 0.55)
	end, function(f: Frame, i: number, life: number)
		f.Position = UDim2.fromOffset(-91 + life * 164, -26 + i % 4 * 12 - life * 13)
		f.Rotation = -11
		f.BackgroundTransparency = 1 - 0.5 * math.sin(math.pi * life)
	end, 1.2)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			-- Local sheet lightning brightens gently, with a longer pause between strikes.
			local charge = math.max(0, math.cos(clock * 2.3)) ^ 6
			light.BackgroundTransparency = 0.81 - charge * 0.23
			light.Size = UDim2.fromOffset(75 + charge * 9, 41 + charge * 5)
			for i, bolt in bolts do
				bolt.Visible = ctx.reduceMotion() or math.cos(clock * 2.3 + (i - 1) * 1.6) > 0.15
				bolt.Rotation = (i * 2 - 3) * (math.sin(clock * 4.1) * 5)
				currents[i](clock * 2.2 + i * 2)
			end
		end,
	}
end
