--!strict

local Kit = require(script.Parent.Kit)

local brass = Color3.fromHex("#CD964A")
local copper = Color3.fromHex("#75442F")
local linen = Color3.fromHex("#FFEDC2")
local steam = Color3.fromHex("#FFF5E3")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local rig = kit.group(ctx.back, 0, 3)
	for _, side in { -1, 1 } do
		kit.link(rig, Vector2.new(side * 24, 0), Vector2.new(side * 14, 23), copper, 0.1, 1.5)
		kit.link(rig, Vector2.new(side * 8, 2), Vector2.new(side * 12, 23), brass, 0.2, 1.5)
	end
	kit.soft(rig, 0, 25, 36, 11, copper, 0)
	kit.soft(rig, 0, 22, 39, 4, brass, 0)
	for x = -9, 9, 9 do
		kit.soft(rig, x, 25, 4, 3, linen, 0.32)
	end
	local propeller = kit.group(rig, -37, 9)
	kit.link(rig, Vector2.new(-37, 9), Vector2.new(-18, 17), copper, 0.1, 3)
	for _, side in { -1, 1 } do
		local blade = kit.soft(propeller, side * 3, side * 8, 7, 19, brass, 0)
		blade.Rotation = -19
	end
	kit.soft(propeller, 0, 0, 6, 6, linen, 0.05)
	kit.particles(ctx.back, 9, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 8, 6, steam, 0.55 + (i % 3) * 0.06)
	end, function(f: Frame, i: number, life: number, clock: number)
		f.Position = UDim2.fromOffset(-35 - life * 86, 9 - life * 26 + math.sin(clock * 2 + i) * life * 8)
		f.Size = UDim2.fromOffset(5 + 23 * life, 4 + 12 * life)
		f.BackgroundTransparency = 1 - 0.46 * math.sin(life * math.pi)
	end, 1.8)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			rig.Rotation = math.sin(clock * 1.65) * 4
			propeller.Rotation = (clock * 320) % 360
		end,
	}
end
