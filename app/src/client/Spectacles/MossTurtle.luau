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
	kit.emitter({
		kind = "pollen",
		burstPhase = 0.44,
		burstEvery = 2,
		burst = 3,
		trickle = 0,
		direction = Vector2.new(-0.48, -1),
		speed = 27,
		lifetime = 0.82,
		size = 4,
		offset = Vector2.new(-14, -24),
		colors = { mint, spore },
	})

	return {
		frequency = 0.85,
		step = function(_dt: number, _t: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			shell.Rotation = math.sin(cycle) * 9 * ctx.power + 12 * ctx.brake
			shell.Position = UDim2.fromOffset(-3 - 5 * ctx.brake, 5 + 4 * ctx.prep)
			clover.Rotation = math.sin(cycle + 1) * 14 * ctx.power - 20 * ctx.brake
		end,
	}
end
