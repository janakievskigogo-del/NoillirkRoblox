--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local colors = { Color3.fromHex("#9EE4CA"), Color3.fromHex("#D4BDFF"), Color3.fromHex("#FFCE8A") }
	local shell = kit.group(ctx.back, -3, 1)
	local last = Vector2.zero
	for k = 1, 26 do
		local u = k / 26
		local angle = u * math.pi * 3.65
		local nextPoint = Vector2.new(math.cos(angle) * u * 26, math.sin(angle) * u * 21)
		kit.link(shell, last, nextPoint, colors[math.min(3, 1 + math.floor(u * 2.9))], 0.34, 2.4)
		last = nextPoint
	end
	kit.particles(ctx.front, 9, function(parent: Instance, i: number)
		local d = 7 + i % 3 * 3
		local bubble = kit.ring(parent, 0, 0, d, d, colors[i % 3 + 1], 1.2, 0.25)
		kit.ring(bubble, d * 0.52, d * 0.51, d * 0.42, d * 0.46, colors[(i + 1) % 3 + 1], 1, 0.45)
		kit.soft(bubble, d * 0.28, d * 0.25, 3, 1.5, Color3.new(1, 1, 1), 0.4)
		return bubble
	end, function(bubble: Frame, i: number, life: number, _t: number)
		local angle = life * 7 + i * 2.4
		bubble.Position =
			UDim2.fromOffset(-10 + math.cos(angle) * (24 + life * 36), 3 - life * 82 + math.sin(angle) * 12)
		bubble.Rotation = life * 65
	end, 3.2)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			shell.Rotation = -10 + math.sin(t * 2) * 8
		end,
	}
end
