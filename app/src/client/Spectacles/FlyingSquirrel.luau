--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local amber, edge, cream = Color3.fromHex("#CA915F"), Color3.fromHex("#67493D"), Color3.fromHex("#F6D5AC")
	local sails = {}
	for _, side in { -1, 1 } do
		local shoulder = kit.group(ctx.back, side * 7, 0)
		-- Trace the web between the high forepaw and the trailing ankle, with a scooped outer edge.
		local function edgeAt(u: number, upper: boolean): Vector2
			local sag = math.sin(u * math.pi)
			local y = if upper then -4 - 23 * u + sag * 3 else 20 - 47 * u + sag * 8
			return Vector2.new(side * 47 * u, y)
		end
		for k = 1, 18 do
			local u = (k - 0.5) / 18
			local membrane = kit.link(shoulder, edgeAt(u, true), edgeAt(u, false), amber, 0, 3.6)
			kit.gradient(membrane, amber:Lerp(cream, 0.25 * u), amber:Lerp(edge, 0.25), 0)
		end
		for k = 1, 8 do
			for _, upper in { true, false } do
				kit.link(shoulder, edgeAt((k - 1) / 8, upper), edgeAt(k / 8, upper), edge, 0.25, 1.6)
			end
		end
		kit.link(shoulder, Vector2.new(0, 8), edgeAt(0.89, true), cream, 0.43, 2)
		kit.soft(shoulder, side * 47, -27, 8, 6, cream)
		table.insert(sails, { shoulder = shoulder, side = side })
	end
	local tail = kit.group(ctx.back, -4, 12)
	for k = -1, 1 do
		kit.soft(tail, -7 + k * 3, 15, 10, 33, if k == -1 then cream else amber).Rotation = 22 - k * 8
	end
	kit.particles(ctx.back, 10, function(parent: Instance, i: number)
		local leaf =
			kit.soft(parent, 0, 0, 10, 5, Color3.fromHex(if i % 2 == 0 then "#D5B36E" else "#81B88A"), 0.3)
		kit.soft(leaf, 5, 2.5, 6, 1, edge, 0.5)
		return leaf
	end, function(leaf: Frame, i: number, life: number, t: number)
		leaf.Position = UDim2.fromOffset(-92 + i * 33 % 184 + math.sin(t + i) * 16, -87 + life * 149)
		leaf.Rotation = 18 + math.sin(life * 8 + i) * 62
	end, 3.1)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			local bank = math.sin(t * 1.9)
			for _, sail in sails do
				sail.shoulder.Rotation = bank * 7 + sail.side * math.sin(t * 2.7) * 2
			end
			tail.Rotation = -14 + bank * 11
		end,
	}
end
