--!strict
local Kit = require(script.Parent.Kit)

local cyan = Color3.fromHex("#06B6D4")
local light = Color3.fromHex("#A5F3FC")
local gold = Color3.fromHex("#FEF08A")

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local tail = kit.group(ctx.back, -11, 13)
	local plasma = kit.ribbon(tail, 0, 0, 127, 13, 22, cyan, 12)
	local glow = kit.ribbon(tail, 0, 0, 110, 12, 10, light, 10)
	local core = kit.ribbon(tail, 2, -2, 103, 10, 5, gold, 10)
	local head = kit.soft(ctx.back, 0, 13, 42, 20, cyan, 0.43)
	kit.gradient(head, gold, cyan, 24)
	kit.emitter({
		kind = "star",
		burstPhase = 0.36,
		burstEvery = 1,
		burst = 5,
		trickle = 3,
		direction = Vector2.new(-1, 0.5),
		speed = 98,
		gravity = 0,
		lifetime = 0.85,
		size = 8,
		offset = Vector2.new(-30, 13),
		colors = { gold, light, cyan },
	})
	local function pose(clock: number)
		tail.Rotation = 157 + math.sin(clock * 2.6) * 8
		plasma(clock * 5.1)
		glow(clock * 5.1 + 0.11)
		core(clock * 5.1 + 0.22)
		head.Rotation = -22
	end
	return {
		frequency = 1.6,
		step = function(_dt, clock)
			pose(clock)
		end,
		rest = function()
			pose(0)
		end,
		bodyMotion = function(clock)
			return -22, math.sin(clock * 4) * 4
		end,
	}
end
