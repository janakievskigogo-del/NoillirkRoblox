--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local fire = {
		{
			count = 11,
			length = 205,
			thick = 24,
			spread = 90,
			tilt = 5,
			colors = { Color3.fromHex("#B8321E"), Color3.fromHex("#D8352A"), Color3.fromHex("#F06A2A") },
			tip = Color3.fromHex("#FFD15A"),
			alpha = 0.05,
			tipAlpha = 0.55,
		},
		{
			count = 9,
			length = 145,
			thick = 20,
			spread = 75,
			tilt = 8,
			colors = { Color3.fromHex("#FF8A3C"), Color3.fromHex("#F06A2A") },
			tip = Color3.fromHex("#FFF1A8"),
			alpha = 0.05,
			tipAlpha = 0.4,
		},
		{
			count = 7,
			length = 85,
			thick = 15,
			spread = 60,
			tilt = 10,
			colors = { Color3.fromHex("#FFD15A") },
			tip = Color3.fromHex("#FFFFFF"),
			alpha = 0.1,
			tipAlpha = 0.35,
		},
	}
	local wings: { Kit.Wing } = {}
	for layer, spec in fire do
		for _, side in { -1, 1 } do
			table.insert(wings, kit.featherWing(ctx.back, side * 6, -27 + layer * 2, side, spec))
		end
	end
	local gold = Color3.fromHex("#FFD15A")
	local core = kit.soft(ctx.back, 0, -7, 54, 48, gold, 0.48)
	kit.soft(core, 27, 22, 30, 33, Color3.fromHex("#FFF5B5"), 0.42)
	local plumes = {}
	for i = 1, 7 do
		local plume = kit.soft(ctx.back, (i - 4) * 17, -17, 12, 36, Color3.fromHex("#FF942F"), 0.55)
		kit.soft(plume, 6, 22, 6, 22, gold, 0.48)
		plumes[i] = plume
	end

	local emberColors =
		{ Color3.fromHex("#FFF6C2"), gold, Color3.fromHex("#FF8A3C"), Color3.fromHex("#FF4D8D") }
	kit.particles(ctx.front, 20, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 5, 7, emberColors[i % #emberColors + 1], 0.32)
	end, function(ember: Frame, i: number, life: number, clock: number)
		local size = (3 + i % 4 * 2) * math.sin(life * math.pi)
		ember.Position =
			UDim2.fromOffset(math.sin(i * 2.1 + clock * 1.6) * (24 + life * 140), 17 - life * 140)
		ember.Size = UDim2.fromOffset(size, size * 1.5)
		ember.Rotation = math.sin(clock * 2 + i) * 27
	end, 1.7)

	return {
		step = function(_dt: number, clock: number, _alpha: number)
			local still = ctx.reduceMotion()
			for i, wing in wings do
				local layer = math.ceil(i / 2)
				local flap = if still then -6 else math.sin(clock * 2.5 - layer * 0.35) * 18 - 6
				kit.flapWing(wing, clock * 1.4 + layer * 0.5, flap, if still then 0 else 6 + layer)
			end
			for i, plume in plumes do
				local height = 35 + math.sin(clock * 7 + i) * 7
				plume.Size = UDim2.fromOffset(12, height)
				plume.Position = UDim2.fromOffset((i - 4) * 17, 2 - height * 0.5)
				plume.Rotation = (i - 4) * 7 + math.sin(clock * 4 + i) * 8
			end
			core.Size = UDim2.fromOffset(54 + math.sin(clock * 5) * 4, 48 + math.sin(clock * 6) * 3)
		end,
	}
end
