--!strict

local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local bone = Color3.fromHex("#EDE6D3")
	local ghost = Color3.fromHex("#4DE8FF")
	local blue = Color3.fromHex("#2B7CFF")
	local ice = Color3.fromHex("#BDF7FF")
	local body = kit.group(ctx.back, 0, -6)
	kit.soft(body, 0, -52, 172, 188, Color3.fromHex("#21557C"), 0.78)

	local wingRoot = kit.group(body, 0, -58)
	local wings = {}
	for _, spec in
		{
			{
				count = 5,
				length = 144,
				thick = 27,
				spread = 67,
				tilt = -12,
				colors = { ghost },
				tip = blue,
				alpha = 0.61,
				tipAlpha = 0.93,
			},
			{
				count = 5,
				length = 148,
				thick = 4,
				spread = 67,
				tilt = -12,
				colors = { bone },
				tip = ice,
				alpha = 0.06,
				tipAlpha = 0.29,
			},
		}
	do
		for _, side in { -1, 1 } do
			table.insert(wings, kit.featherWing(wingRoot, side * 5, 0, side, spec))
		end
	end
	local spine, ribs = {}, {}
	for k = 1, 18 do
		local width = 6 + k * 0.65
		spine[k] = kit.soft(body, 0, 0, width, width * 0.72, bone, 0.22)
	end
	for k = 1, 6 do
		ribs[k] = kit.ring(body, 0, 0, 28 + k * 5, 17, ice, 2.5, 0.27)
	end
	local skull = kit.soft(body, 0, -130, 43, 28, Color3.fromHex("#E8FBFF"), 0.16)
	for _, side in { -1, 1 } do
		kit.soft(skull, 21 + side * 10, 12, 10, 7, Color3.fromHex("#143659"), 0.1)
		kit.soft(skull, 21 + side * 10, 12, 5, 4, ghost, 0.33)
		local horn = kit.soft(skull, 21 + side * 17, -4, 5, 19, bone, 0.14)
		horn.Rotation = side * 28
	end
	local jaw = kit.soft(skull, 22, 29, 32, 8, bone, 0.17)

	kit.particles(ctx.front, 12, function(parent: Instance, i: number)
		return kit.soft(parent, 0, 0, 9, 22, if i % 3 == 0 then blue else ghost, 0.47)
	end, function(flame: Frame, i: number, life: number, clock: number)
		local pulse = math.sin(life * math.pi)
		flame.Position = UDim2.fromOffset(((i % 8) - 3.5) * 21 + math.sin(clock * 5 + i) * 6, 40 - life * 91)
		flame.Size = UDim2.fromOffset(9 * pulse, (18 + i % 4 * 3) * pulse)
		flame.Rotation = math.sin(clock * 7 + i) * 17
	end, 1.25)
	kit.particles(ctx.back, 12, function(parent: Instance, _i: number)
		return kit.soft(parent, 0, 0, 6, 6, ice, 0.4)
	end, function(wisp: Frame, i: number, life: number, _clock: number)
		local angle = life * 9 + i
		wisp.Position =
			UDim2.fromOffset(math.cos(angle) * (30 + life * 62), 63 - life * 225 + math.sin(angle) * 9)
		local size = (4 + i % 4) * math.sin(life * math.pi)
		wisp.Size = UDim2.fromOffset(size, size)
	end, 3.4)
	return {
		step = function(_dt: number, clock: number, _alpha: number)
			for k, vertebra in spine do
				local x = math.sin(clock * 1.5 - k * 0.4) * (12 + k * 1.6)
				vertebra.Position = UDim2.fromOffset(x, 60 - k * 9)
				vertebra.Rotation = math.cos(clock * 1.5 - k * 0.4) * 16
			end
			for k, rib in ribs do
				rib.Position = spine[6 + k].Position + UDim2.fromOffset(0, 5)
				rib.Rotation = spine[6 + k].Rotation * 0.75
			end
			wingRoot.Position = spine[13].Position
			local still = ctx.reduceMotion()
			for _, wing in wings do
				kit.flapWing(wing, clock, math.sin(clock * 2.4) * 15 - 6, if still then 0 else 3)
			end
			skull.Position = spine[18].Position - UDim2.fromOffset(0, 17)
			skull.Rotation = math.sin(clock * 1.5) * 8
			jaw.Position = UDim2.fromOffset(22, 29 + math.max(0, math.sin(clock * 2.2)) * 5)
		end,
	}
end
