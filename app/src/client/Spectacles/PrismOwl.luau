--!strict

local Feathers = require(script.Parent.Feathers)
local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Parent.Screen)

local iris = { Color3.fromHex("#93F2F2"), Color3.fromHex("#BEA0FF"), Color3.fromHex("#FFB1D9") }
local pearl = Color3.fromHex("#EEF5FF")

local function feather(kit: Kit.Tools, parent: Instance, index: number)
	local tint = iris[(index - 1) % #iris + 1]
	local shard = kit.group(parent, 0, 0)
	for row, width in { 3, 7, 5, 3 } do
		Screen.frame(shard, {
			Position = UDim2.fromOffset(row - math.floor(width / 2) - 3, (row - 3) * 3),
			Size = UDim2.fromOffset(width, 3),
			BackgroundColor3 = if row == 1 then pearl elseif row == 4 then iris[index % #iris + 1] else tint,
			BackgroundTransparency = 0.24,
		})
	end
	return shard
end
return function(kit: Kit.Tools, ctx: Kit.Context)
	local feathers, eyes, winds = {}, {}, {}
	local wings, _palette, flap = Feathers.birdSpectacle(ctx, "PrismOwl", 8, 1)
	for _, side in { -1, 1 } do
		table.insert(eyes, kit.soft(ctx.front, -1.5 + side * 3, -1.5, 5, 4, iris[1], 0.48))
		for k = 1, 2 do
			table.insert(feathers, { frame = feather(kit, ctx.back, k), k = k, side = side })
		end
		local wind = kit.ring(ctx.back, side * 9, 10, 102, 24, iris[if side == 1 then 1 else 2], 1.2, 0.5)
		wind.Rotation = -side * 12
		table.insert(winds, wind)
	end
	kit.emitter({
		kind = "spark",
		burstPhase = 0.37,
		burstEvery = 1,
		burst = 5,
		trickle = 1.6,
		direction = Vector2.new(0.13, 1),
		speed = 79,
		lifetime = 0.73,
		size = 5,
		offset = Feathers.emitFrom(wings[1], wings[2]),
		stateScale = { sustain = 0.66, decel = 0.35 },
		colors = iris,
	})

	return {
		fullSpeed = true,
		frequency = 1.55,
		step = function(dt: number, clock: number, _alpha: number)
			flap(dt)
			for _, p in feathers do
				local wave = math.sin(clock * 1.8 - p.k * 0.7)
				p.frame.Position = UDim2.fromOffset(p.side * (24 + 11 * p.k), -6 - p.k * 6 + wave * 3)
				p.frame.Rotation = p.side * (25 + p.k * 8 + wave * 7)
			end
			for i, wind in winds do
				wind.Size = UDim2.fromOffset(101 + 13 * math.sin(clock * 1.2 + i), 21 + 4 * i)
			end
			for _, eye in eyes do
				eye.BackgroundTransparency = 0.5 - 0.12 * math.sin(clock * 2)
			end
		end,
	}
end
