--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local primaries = {
		count = 9,
		length = 180,
		thick = 12,
		spread = 38,
		tilt = -6,
		colors = { Color3.fromHex("#FFFFFF"), Color3.fromHex("#E8EEF5") },
		tip = Color3.fromHex("#2E3B4E"),
		alpha = 0,
		tipAlpha = 0.05,
	}
	local coverts = {
		count = 6,
		length = 92,
		thick = 14,
		spread = 34,
		tilt = -2,
		colors = { Color3.fromHex("#C9D6E4") },
		tip = Color3.fromHex("#FFFFFF"),
		alpha = 0,
		tipAlpha = 0.1,
	}
	local wings: { Kit.Wing } = {}
	for _, spec in { primaries, coverts } do
		for _, side in { -1, 1 } do
			table.insert(wings, kit.featherWing(ctx.back, side * 6, -4, side, spec))
		end
	end
	local streams = {}
	for i = 1, 2 do
		local wing = wings[i]
		local side = wing.side
		local feather = wing.feathers[1]
		local tipX = if side > 0 then feather.Size.X.Offset else 0
		local wake = kit.group(feather, tipX, feather.Size.Y.Offset * 0.5)
		wake.Rotation = if side > 0 then 142 else 38
		table.insert(streams, kit.ribbon(wake, 0, 0, 78, 5, 2, Color3.fromHex("#BFE6FF"), 8))
		table.insert(streams, kit.ribbon(wake, 3, side * 8, 59, 3, 1, Color3.fromHex("#FFFFFF"), 7))
	end
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local bank = math.sin(clock * 0.9) * 9
			local still = ctx.reduceMotion()
			for _, wing in wings do
				kit.flapWing(
					wing,
					clock,
					math.sin(clock * 2.2) * 8 + wing.side * bank,
					if still then 0 else 3
				)
			end
			for i, wave in streams do
				wave(clock * 3 + i * 0.45)
			end
		end,
	}
end
