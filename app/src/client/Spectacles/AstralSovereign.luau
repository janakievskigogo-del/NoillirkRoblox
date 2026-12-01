--!strict

local Kit = require(script.Parent.Kit)
local night = Color3.fromHex("#7567CC")
local glacier = Color3.fromHex("#8CCFFF")
local orchid = Color3.fromHex("#ECA5EF")
local star = Color3.fromHex("#FFF0BA")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local wings, pinions = {}, {}
	for _, side in { -1, 1 } do
		table.insert(
			wings,
			kit.featherWing(ctx.back, side * 10, -18, side, {
				count = 7,
				length = 114,
				thick = 11,
				spread = 54,
				tilt = -39,
				colors = { night, glacier, orchid },
				tip = glacier,
				alpha = 0.17,
				tipAlpha = 0.53,
			})
		)
		-- Starlight stitched into the upper edge of each aurora wing.
		local pinion = kit.group(ctx.back, side * 10, -18)
		local previous = Vector2.new(0, 0)
		for k = 1, 4 do
			local p = Vector2.new(side * k * 19, -k * 9 - k * k * 1.3)
			kit.link(pinion, previous, p, glacier, 0.47, 1.3)
			kit.soft(pinion, p.X, p.Y, 4, 4, star, 0.31)
			previous = p
		end
		table.insert(pinions, pinion)
	end
	local tail = kit.group(ctx.back, -2, 13)
	tail.Rotation = 153
	local serpent = kit.ribbon(tail, 0, 0, 99, 11, 9, night, 15)
	local spine = kit.ribbon(tail, 0, -2, 99, 11, 2.6, glacier, 15)
	local stream = kit.ribbon(tail, 1, 4, 104, 13, 2, orchid, 15)
	kit.particles(ctx.back, 18, function(parent: Instance, i: number)
		if i % 3 == 0 then
			local comet = kit.soft(parent, 0, 0, 16, 3, orchid, 0.45)
			kit.soft(comet, 14, 1.5, 5, 5, glacier, 0.34)
			return comet
		end
		local light = kit.soft(parent, 0, 0, 2.5, 8, star, 0.33)
		kit.soft(light, 1.25, 4, 6, 2, star, 0.35)
		return light
	end, function(f: Frame, i: number, life: number)
		local phase = i * 2.4 + life * math.pi * 2
		local rx = 66 + i % 4 * 13
		local x = math.cos(phase) * rx
		local y = math.sin(phase) * 27
		f.Position = UDim2.fromOffset(x, -13 + y - x * 0.22)
		if i % 3 == 0 then
			local dx = -math.sin(phase) * rx
			f.Rotation = math.deg(math.atan2(math.cos(phase) * 27 - dx * 0.22, dx))
		else
			f.Rotation = math.sin(phase) * 20
		end
	end, 4.1)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local sweep = 8 * math.sin(clock * 1.4)
			local ripple = if ctx.reduceMotion() then 0 else 3
			for i, wing in wings do
				kit.flapWing(wing, clock, sweep, ripple)
				pinions[i].Rotation = wing.side * sweep
			end
			local coil = clock * 1.9
			serpent(coil)
			spine(coil)
			stream(coil + 0.3)
			tail.Rotation = 153 + math.sin(coil * 0.55) * 4
		end,
	}
end
