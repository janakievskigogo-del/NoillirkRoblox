--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local cyan, violet = Color3.fromHex("#9EEDE8"), Color3.fromHex("#C9C9FF")
	local wings = {}
	for _, side in { -1, 1 } do
		for k = 1, 2 do
			local w, h = if k == 1 then 62 else 48, if k == 1 then 10 else 8
			local hinge = kit.group(ctx.back, 4 + side * 3, -1 + (k - 1) * 4)
			local vane = kit.soft(hinge, side * w / 2, 0, w, h, if k == 1 then cyan else violet, 0.42)
			local shimmer = kit.gradient(vane, if k == 1 then cyan else violet, Color3.fromHex("#EFF6FF"), 0)
			kit.soft(vane, w / 2, h / 2, w - 7, 1, Color3.fromHex("#5998AA"), 0.38)
			for vein = 1, 3 do
				local bar = kit.soft(vane, w * vein / 4, h / 2, 1, h * 0.73, cyan, 0.48)
				bar.Rotation = side * 31
			end
			table.insert(wings, { hinge = hinge, shimmer = shimmer, side = side, k = k })
		end
	end
	kit.particles(ctx.back, 12, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 10 + i % 4 * 2, 2, if i % 2 == 0 then cyan else violet, 0.39)
	end, function(glint: Frame, i: number, life: number, _t: number)
		local phase = life * 4 + i * 1.7
		glint.Position = UDim2.fromOffset(-16 - life * 92, i % 4 * 11 - 18 + math.sin(phase) * 12)
		glint.Rotation = math.deg(math.atan(-48 * math.cos(phase) / 92))
	end, 1.15)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			for _, wing in wings do
				local beat = if ctx.reduceMotion() then 0 else math.sin(t * 38 + (wing.k - 1) * 0.6)
				wing.hinge.Rotation = wing.side * ((if wing.k == 1 then -32 else 14) + 15 * beat)
				wing.shimmer.Rotation = (if wing.side == 1 then 0 else 180) + 45 * beat
			end
		end,
	}
end
