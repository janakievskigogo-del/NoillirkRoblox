--!strict
-- Noillirk Prime climb: seraphim wing comets, golden-sun and cosmic-purple comet ribbons, two counter-rotating
-- golden starlight arcs around the leviathan and rising cosmic sparkles. The wings live on the body rig.
local Kit = require(script.Parent.Kit)

local gold = Color3.fromHex("#FACC15")
local sun = Color3.fromHex("#FEF08A")
local purple = Color3.fromHex("#8A6BE0")
local silver = Color3.fromHex("#F1F5F9")
local downstroke = 0.44

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local wingTips = {
		kit.bodyAnchor(ctx.body, "LeftWingTip", ctx.back),
		kit.bodyAnchor(ctx.body, "RightWingTip", ctx.back),
	}
	local core = kit.bodyAnchor(ctx.body, "Coil", ctx.back)
	local ribbons = {
		Kit.taperedRibbon(ctx.back, 6, { sun, gold, purple }, "PrimeComet"),
		Kit.taperedRibbon(ctx.back, 6, { purple, silver, gold }, "PrimeComet"),
	}
	local rings = { kit.arc(ctx.back, 3, gold, 0.3), kit.arc(ctx.back, 3, sun, 0.45) }
	kit.emitter({
		kind = "comet",
		burstPhase = downstroke,
		burstEvery = 1,
		burst = 3,
		trickle = 1,
		direction = Vector2.new(0.1, 1),
		speed = 100,
		lifetime = 0.68,
		size = 9,
		offset = function(i)
			return wingTips[i % #wingTips + 1]()
		end,
		colors = { gold, purple, silver },
	})
	kit.emitter({
		kind = "crystal",
		burstPhase = downstroke,
		burstEvery = 1,
		burst = 4,
		trickle = 1,
		direction = Vector2.new(-0.16, -1),
		speed = 55,
		gravity = 0,
		lifetime = 0.8,
		size = 7,
		offset = function(i)
			return core() + Vector2.new((i % 5 - 2) * 14, 8)
		end,
		colors = { sun, purple, silver },
		layer = ctx.front,
	})
	local function pose(clock: number, energy: number)
		local center = core()
		for i, draw in ribbons do
			local spin = clock * 0.9 + i * math.pi
			draw(function(u)
				local a = spin + u * 2.6
				local r = 46 + 16 * u
				return center + Vector2.new(math.cos(a) * r, math.sin(a) * r * 0.42 - u * 22)
			end, 4 * energy + 1, 0.7 * energy)
		end
		for i, draw in rings do
			local turn = if i == 1 then clock * 0.8 else -clock * 0.65
			local rx = 58 + i * 12
			draw(center.X, center.Y, rx, rx * 0.36, turn, turn + 2.2, 2.5)
		end
	end
	return {
		frequency = 1.4,
		step = function(_dt, clock, alpha)
			pose(clock, alpha)
		end,
		rest = function(alpha)
			pose(0, alpha * 0.6)
		end,
	}
end
