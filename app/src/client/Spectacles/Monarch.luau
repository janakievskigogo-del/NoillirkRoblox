--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local ink, orange, amber = Color3.fromHex("#2A2330"), Color3.fromHex("#F18138"), Color3.fromHex("#FFB550")
	local wings = {}
	for _, side in { -1, 1 } do
		for k = 1, 2 do
			local fore = k == 1
			local w, h = if fore then 60 else 42, if fore then 36 else 30
			local hinge = kit.group(ctx.back, side * 2, if fore then -1 else 5)
			local panel = kit.soft(hinge, side * w / 2, 0, w, h, ink)
			-- The black between the orange cells forms the veins. Scale coordinates keep them attached through the fold.
			for cell = 1, 3 do
				local fill = kit.soft(panel, 0, 0, 1, 1, if cell == 1 then amber else orange, 0.05)
				kit.gradient(
					fill,
					if cell == 1 then amber else orange,
					Color3.fromHex("#E56E2E"),
					if side > 0 then 0 else 180
				)
				fill.Position = UDim2.fromScale(if side > 0 then 0.48 else 0.52, 0.5 + (cell - 2) * 0.215)
				fill.Size = UDim2.fromScale(if cell == 2 then 0.69 else 0.49, 0.19)
				fill.Rotation = side * (cell - 2) * 8
			end
			for dot = 1, 4 do
				local mark = kit.soft(panel, 0, 0, 3, 3, Color3.fromHex("#FFF3DD"), 0.3)
				local u = 0.82 + math.sin(dot * math.pi / 5) * 0.11
				mark.Position = UDim2.fromScale(if side > 0 then u else 1 - u, 0.28 + (dot - 1) * 0.145)
			end
			table.insert(wings, { hinge = hinge, panel = panel, side = side, fore = fore, w = w, h = h })
		end
	end
	kit.particles(ctx.back, 11, function(parent: Instance, i: number)
		local d = 2 + i % 3
		return kit.soft(parent, 0, 0, d, d, if i % 2 == 0 then amber else Color3.fromHex("#FFE9B8"), 0.34)
	end, function(pollen: Frame, i: number, life: number, t: number)
		pollen.Position =
			UDim2.fromOffset(math.cos(i * 2.4) * (26 + 51 * life) + math.sin(t * 1.8 + i) * 7, 13 - life * 91)
	end, 2.4)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local spread = 0.67 + 0.33 * math.cos(t * 6)
			for _, wing in wings do
				wing.panel.Size = UDim2.fromOffset(wing.w * spread, wing.h)
				wing.panel.Position = UDim2.fromOffset(wing.side * wing.w * spread / 2, 0)
				wing.hinge.Rotation = wing.side * ((if wing.fore then -37 else 25) + math.sin(t * 5) * 7)
			end
		end,
	}
end
