--!strict
local Kit = require(script.Parent.Kit)

local scarlet = Color3.fromHex("#FB3153")
local rose = Color3.fromHex("#FDA4AF")
local bright = Color3.fromHex("#FFDFE5")

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local ring = kit.ring(ctx.back, 0, 4, 115, 44, scarlet, 4, 0.19)
	local shine = kit.arc(ctx.front, 10, rose, 0.27)
	local ribbons = {}
	for i = 1, 3 do
		local pivot = kit.group(ctx.back, (i - 2) * 16, 18)
		local stroke =
			kit.ribbon(pivot, 0, 0, 72 + i * 12, 7 + i * 2, 5 + i, if i == 2 then rose else scarlet, 9)
		ribbons[i] = { pivot = pivot, stroke = stroke }
	end
	kit.emitter({
		kind = "spark",
		burstPhase = 0.45,
		burstEvery = 1,
		burst = 4,
		trickle = 3,
		direction = Vector2.new(0, -1),
		speed = 63,
		spread = 0.12,
		gravity = 0,
		lifetime = 0.84,
		size = 6,
		offset = function(i)
			return Vector2.new((i % 3 - 1) * 15, -21)
		end,
		colors = { scarlet, rose, bright },
	})
	local function pose(clock: number)
		local beat = math.sin(ctx.phase * math.pi * 2)
		local w, h = 115 + beat * 12, 45 + beat * 8
		ring.Size = UDim2.fromOffset(w, h)
		ring.Rotation = -16 + beat * 9
		shine(0, 4, w / 2, h / 2, 0.34 + clock * 1.38, 2.19 + clock * 1.38, 5)
		for i, ribbon in ribbons do
			ribbon.pivot.Rotation = -90 + 11 * (i - 2) + math.sin(clock * 1.72 + i) * 12
			ribbon.stroke(clock * 4 + i * 1.67)
		end
	end
	return {
		frequency = 0.88,
		step = function(_dt, clock)
			pose(clock)
		end,
		rest = function()
			pose(0)
		end,
		bodyMotion = function(_, phase)
			return 3 * math.sin(phase * math.pi * 2), 8 * math.sin(phase * math.pi * 2 + 0.5)
		end,
	}
end
