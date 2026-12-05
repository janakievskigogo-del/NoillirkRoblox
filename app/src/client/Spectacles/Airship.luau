--!strict

local Kit = require(script.Parent.Kit)

local BURST_PHASE = 0.32

local brass = Color3.fromHex("#CD964A")
local copper = Color3.fromHex("#75442F")
local linen = Color3.fromHex("#FFEDC2")
local steam = Color3.fromHex("#FFF5E3")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local rig = kit.group(ctx.back, 0, 3)
	local rigOrigin = Vector2.new(-37, 12)
	local propellerAngle = 0
	for _, side in { -1, 1 } do
		kit.link(rig, Vector2.new(side * 24, 0), Vector2.new(side * 14, 23), copper, 0.1, 1.5)
		kit.link(rig, Vector2.new(side * 8, 2), Vector2.new(side * 12, 23), brass, 0.2, 1.5)
	end
	kit.soft(rig, 0, 25, 36, 11, copper, 0)
	kit.soft(rig, 0, 22, 39, 4, brass, 0)
	for x = -9, 9, 9 do
		kit.soft(rig, x, 25, 4, 3, linen, 0.32)
	end
	local propeller = kit.group(rig, -37, 9)
	kit.link(rig, Vector2.new(-37, 9), Vector2.new(-18, 17), copper, 0.1, 3)
	for _, side in { -1, 1 } do
		local blade = kit.soft(propeller, side * 3, side * 8, 7, 19, brass, 0)
		blade.Rotation = -19
	end
	kit.soft(propeller, 0, 0, 6, 6, linen, 0.05)
	kit.emitter({
		kind = "wisp",
		burstPhase = BURST_PHASE,
		burstEvery = 1,
		burst = 4,
		trickle = 2,
		direction = Vector2.new(-1, -0.25),
		speed = 77,
		lifetime = 0.83,
		size = 6,
		offset = function()
			return rigOrigin
		end,
		colors = { steam, linen },
	})

	return {
		frequency = 2.15,
		step = function(dt: number, clock: number, _alpha: number)
			local cycle = ctx.phase * math.pi * 2
			local pulse = 0.5 + 0.5 * math.cos(cycle - BURST_PHASE * math.pi * 2)
			rig.Rotation = math.sin(clock * 1.65) * 4 - 5 * ctx.power + 15 * ctx.brake
			rig.Position = UDim2.fromOffset(-3 * ctx.brake, 3 + 3 * ctx.prep - 3 * ctx.power)
			local angle = math.rad(rig.Rotation)
			rigOrigin = Vector2.new(rig.Position.X.Offset, rig.Position.Y.Offset)
				+ Vector2.new(
					-37 * math.cos(angle) - 9 * math.sin(angle),
					-37 * math.sin(angle) + 9 * math.cos(angle)
				)
			local degreesPerSecond = 100 + (260 + 110 * pulse) * ctx.power - 245 * ctx.brake
			propellerAngle = if dt == 0 then 0 else (propellerAngle + dt * degreesPerSecond) % 360
			propeller.Rotation = propellerAngle
		end,
	}
end
