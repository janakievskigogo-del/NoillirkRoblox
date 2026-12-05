--!strict

local Kit = require(script.Parent.Kit)
local cobalt = Color3.fromHex("#315694")
local indigo = Color3.fromHex("#1D345E")
local sky = Color3.fromHex("#7CE7FF")
local gold = Color3.fromHex("#EBC374")

return function(kit: Kit.Tools, ctx: Kit.Context)
	local axle = kit.group(ctx.back, 0, -2)
	local panels, waves = {}, {}
	for _, side in { -1, 1 } do
		kit.link(axle, Vector2.new(side * 12, 0), Vector2.new(side * 82, 0), gold, 0.12, 3)
		local mount = kit.group(axle, side * 56, 0)
		local panel = kit.soft(mount, 0, 0, 65, 21, indigo, 0.02)
		-- Scale-space cells stay attached as the solar arrays turn edge-on.
		for col = 1, 5 do
			for row = 1, 2 do
				local cell = kit.soft(panel, 0, 0, 1, 1, if (row + col) % 3 == 0 then sky else cobalt, 0.31)
				cell.Position = UDim2.fromScale((col - 0.5) / 5, (row - 0.5) / 2)
				cell.Size = UDim2.fromScale(0.17, 0.38)
			end
		end
		table.insert(panels, panel)
	end
	local radar = kit.group(ctx.back, 10, -18)
	radar.Rotation = 32
	for i = 1, 3 do
		local wave = kit.ring(radar, 0, 0, 1, 1, sky, 1.4, 0.25)
		waves[i] = { ring = wave, stroke = wave:FindFirstChildOfClass("UIStroke") }
	end
	kit.emitter({
		kind = "spark",
		burstPhase = 0.32,
		burstEvery = 1,
		burst = 5,
		trickle = 1,
		direction = Vector2.new(0, 1),
		speed = 88,
		lifetime = 0.62,
		size = 4,
		offset = function(serial)
			return Vector2.new(if serial % 2 == 0 then -9 else 9, 9)
		end,
		colors = { sky, gold },
	})

	return {
		frequency = 1.9,
		step = function(_dt: number, clock: number, _alpha: number)
			axle.Rotation = -13 + math.sin(clock * 0.8) * 7 + 21 * ctx.brake
			radar.Rotation = 32 - 32 * ctx.brake
			for _, panel in panels do
				panel.Size = UDim2.fromOffset(65, 7 + 15 * math.abs(math.cos(clock * 1.15)) * (1 - ctx.brake))
			end
			for i, wave in waves do
				local phase = (ctx.phase + (i - 0.5) / 3) % 1
				wave.ring.Position = UDim2.fromOffset(0, -phase * 66)
				wave.ring.Size = UDim2.fromOffset(9 + phase * 55, 3 + phase * 14)
				if wave.stroke then
					wave.stroke.Transparency = 1 - 0.8 * math.sin(phase * math.pi)
				end
			end
		end,
	}
end
