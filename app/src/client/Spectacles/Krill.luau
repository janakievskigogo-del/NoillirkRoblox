--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local blush, shell, glass =
		Color3.fromHex("#FFAFC6"), Color3.fromHex("#D96385"), Color3.fromHex("#C1F6F5")
	local tail = kit.group(ctx.back, -13, 7)
	local joints = {}
	local parent = tail
	for i = 1, 4 do
		local pivot = kit.group(parent, if i == 1 then 0 else -7, 0)
		kit.soft(pivot, -4, 0, 13 - i, 10 - i, if i % 2 == 0 then shell else blush, 0.23)
		table.insert(joints, pivot)
		parent = pivot
	end
	for i = -1, 1 do
		local fin = kit.soft(parent, -6, i * 4, 14, 6, blush, 0.35)
		fin.Rotation = -i * 27
	end
	kit.particles(ctx.back, 10, function(layer: Instance, i: number)
		local d = 4 + i % 4 * 2
		local bubble = kit.ring(layer, 0, 0, d, d, glass, 1, 0.36)
		kit.soft(bubble, d * 0.32, d * 0.29, 2, 1, Color3.new(1, 1, 1), 0.45)
		return bubble
	end, function(bubble: Frame, i: number, life: number, t: number)
		bubble.Position = UDim2.fromOffset(
			-25 - life * (24 + i % 4 * 8) + math.sin(t * 2 + i) * 5,
			14 - life * (60 + i % 3 * 15)
		)
	end, 1.7)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local flick = math.max(0, math.sin(t * 4)) ^ 3
			tail.Position = UDim2.fromOffset(-13, 7 + math.sin(t * 3) * 2)
			for i, joint in joints do
				joint.Rotation = 9 + i * 2 + math.sin(t * 4 - i * 0.45) * 6 - flick * (5 + i)
			end
		end,
	}
end
