--!strict

local Kit = require(script.Parent.Kit)
local gold = Color3.fromHex("#FFD168")
local pearl = Color3.fromHex("#FFF3CC")
local prism = {
	Color3.fromHex("#FA90B8"),
	Color3.fromHex("#9F9AFB"),
	Color3.fromHex("#69E5E8"),
	Color3.fromHex("#AFEBA5"),
}

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wings, mantles, rings = {}, {}, {}
	for _, side in { -1, 1 } do
		table.insert(
			wings,
			kit.featherWing(ctx.back, side * 14, -8, side, {
				count = 8,
				length = 137,
				thick = 13,
				spread = 57,
				tilt = -23,
				colors = prism,
				tip = gold,
				alpha = 0.18,
				tipAlpha = 0.4,
			})
		)
		table.insert(
			mantles,
			kit.featherWing(ctx.back, side * 12, -9, side, {
				count = 5,
				length = 74,
				thick = 10,
				spread = 37,
				tilt = -29,
				colors = { gold, pearl },
				tip = gold,
				alpha = 0.12,
				tipAlpha = 0.36,
			})
		)
		local ring = kit.ring(ctx.back, 0, -5, 121, 45, if side == 1 then gold else prism[3], 1.6, 0.46)
		ring.Rotation = side * 27
		table.insert(rings, ring)
	end
	local crown = kit.group(ctx.front, 0, -49)
	kit.soft(crown, 0, 0, 27, 5, gold, 0.08)
	for i = -2, 2 do
		local height = if i % 2 == 0 then 10 else 7
		local point = kit.soft(crown, i * 5.4, -height / 2, 3.5, height, gold, 0.12)
		point.Rotation = i * 7
		kit.soft(crown, i * 5.8, -height, 4, 4, prism[(i + 2) % #prism + 1], 0.24)
	end
	local contrails = {}
	for i, color in prism do
		local ray = kit.group(ctx.back, 7, 9 + i * 2)
		ray.Rotation = 164 - i * 2
		contrails[i] = kit.ribbon(ray, 0, 0, 77 + i * 8, 5, 2, color, 10)
	end
	kit.particles(ctx.back, 16, function(parent: Instance, i: number)
		local color = prism[(i - 1) % #prism + 1]
		local comet = kit.soft(parent, 0, 0, 14, 3, color, 0.46)
		kit.soft(comet, 12, 1.5, 5, 5, pearl, 0.34)
		return comet
	end, function(f: Frame, i: number, life: number)
		local side = if i % 2 == 0 then 1 else -1
		local angle = life * 1.6 + i * 0.47
		f.Position = UDim2.fromOffset(side * (26 + 89 * life), 2 - 39 * math.sin(angle) - life * 30)
		f.Rotation = math.deg(math.atan2(-62 * math.cos(angle) - 30, side * 89))
	end, 2.25)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local wave = math.sin(clock * 1.55)
			local ripple = if ctx.reduceMotion() then 0 else 2.7
			for i, wing in wings do
				kit.flapWing(wing, clock, wave * 7, ripple)
				kit.flapWing(mantles[i], clock, wave * 6, ripple * 0.45)
				rings[i].Rotation = (i * 2 - 3) * (27 + wave * 7)
			end
			crown.Position = UDim2.fromOffset(math.sin(clock * 0.85) * 19, -48 + math.cos(clock * 0.85) * 5)
			crown.Rotation = math.sin(clock * 0.85) * 9
			for i, contrail in contrails do
				contrail(clock * 2.1 + i * 0.47)
			end
		end,
	}
end
