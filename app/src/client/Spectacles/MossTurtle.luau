--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local moss, mint, spore = Color3.fromHex("#649D63"), Color3.fromHex("#A7DD82"), Color3.fromHex("#DDF2AC")
	local shell = kit.group(ctx.back, -3, 5)
	kit.soft(shell, 0, 0, 44, 28, moss)
	for i = 1, 5 do
		local angle = i * math.pi * 2 / 5
		local scale = kit.soft(shell, math.cos(angle) * 16, math.sin(angle) * 9, 11, 7, mint, 0.3)
		scale.Rotation = math.deg(angle)
	end
	local clover = kit.group(ctx.back, -8, -8)
	kit.link(clover, Vector2.zero, Vector2.new(-8, -21), moss, 0.1, 3)
	for i = 1, 3 do
		local a = i * math.pi * 2 / 3 - math.pi / 6
		local leaf = kit.soft(clover, -8 + 5 * math.cos(a), -21 + 5 * math.sin(a), 12, 9, mint)
		leaf.Rotation = math.deg(a)
	end
	kit.particles(ctx.back, 11, function(parent: Instance, i: number)
		if i % 3 ~= 0 then
			return kit.soft(parent, 0, 0, 4, 4, spore, 0.37)
		end
		local tuft = kit.group(parent, 0, 0)
		for k = 1, 3 do
			local a = k * math.pi * 2 / 3
			kit.soft(tuft, math.cos(a) * 2.4, math.sin(a) * 2.4, 5, 4, mint, 0.32).Rotation = math.deg(a)
		end
		return tuft
	end, function(sprite: Frame, i: number, life: number, t: number)
		sprite.Position =
			UDim2.fromOffset(-7 + math.sin(i * 2.4) * (13 + life * 35) + math.sin(t + i) * 9, -10 - life * 90)
		sprite.Rotation = i * 31 + life * 95
	end, 3)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			shell.Rotation = math.sin(t * 1.7) * 9
			clover.Rotation = math.sin(t * 2.4) * 11
		end,
	}
end
