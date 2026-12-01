--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context)
	local white, fold, air = Color3.fromHex("#FFFDF3"), Color3.fromHex("#B9CADC"), Color3.fromHex("#BFEFFF")
	local streams = {}
	for k = 1, 2 do
		local inlet = kit.group(ctx.back, -14, k * 7 - 5)
		inlet.Rotation = 158 + k * 7
		streams[k] = kit.ribbon(inlet, 0, 0, 43 + k * 9, 3 + k, 2, air, 6)
	end
	local planes: { Frame } = {}
	local trails: { { Frame } } = {}
	local function flight(i: number, life: number): Vector2
		local side = if i % 2 == 0 then 1 else -1
		return Vector2.new(
			side * (24 + (i % 3) * 15 + life * 28) + math.sin(life * 5 + i) * 24,
			44 - life * 177
		)
	end
	kit.particles(ctx.back, 5, function(parent: Instance, i: number)
		local sprite = kit.group(parent, 0, 0)
		local plane = kit.group(sprite, 0, 0)
		kit.link(plane, Vector2.new(-8, -6), Vector2.new(10, 0), white, 0.18, 4)
		kit.link(plane, Vector2.new(-6, 4), Vector2.new(10, 0), fold, 0.18, 3)
		kit.link(plane, Vector2.new(-5, 0), Vector2.new(10, 0), white, 0.18, 3)
		planes[i] = plane
		trails[i] = {}
		for k = 1, 4 do
			trails[i][k] = kit.soft(sprite, 0, 0, 6 - k * 0.7, 2, air, 0.35 + k * 0.1)
		end
		return sprite
	end, function(_sprite: Frame, i: number, life: number, _t: number)
		local pos = flight(i, life)
		local heading = flight(i, life + 0.005) - pos
		planes[i].Position = UDim2.fromOffset(pos.X, pos.Y)
		planes[i].Rotation = math.deg(math.atan2(heading.Y, heading.X))
		for k, dash in trails[i] do
			local previous = flight(i, math.max(0, life - k * 0.04))
			dash.Visible = life > k * 0.04
			dash.Position = UDim2.fromOffset(previous.X, previous.Y)
			dash.Rotation = planes[i].Rotation
		end
	end, 1.9)
	return {
		step = function(_dt: number, t: number, _alpha: number)
			for i, update in streams do
				update(t * 3 + i)
			end
		end,
	}
end
