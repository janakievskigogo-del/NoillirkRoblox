--!strict

local Kit = require(script.Parent.Kit)

local gold = Color3.fromHex("#E6A132")
local cream = Color3.fromHex("#FFF3D1")

-- Golden-white air arcs pulse under the wingtips on the POWER DOWNSTROKE; golden wind lines trail the
-- SOAR UPWARD. The wings themselves are part of the mascot sprite.
return function(kit: Kit.Tools, ctx: Kit.Context)
	local rig = kit.group(ctx.back, 0, 0)
	local arcs = {
		near = { kit.arc(rig, 7, cream, 0.1), kit.arc(rig, 7, gold, 0.3) },
		far = { kit.arc(rig, 7, cream, 0.1), kit.arc(rig, 7, gold, 0.3) },
	}
	local winds = {}
	for i = 1, 6 do
		winds[i] = kit.link(rig, Vector2.zero, Vector2.new(0, 1), if i % 2 == 0 then cream else gold, 0.25, 2)
		winds[i].Visible = false
	end

	return {
		frequency = 1.6,
		fullSpeed = true,
		step = function(_dt: number, _clock: number, _alpha: number)
			local phase = ctx.phase
			local down = math.max(0, math.sin(math.pi * (phase - 0.12) / 0.4)) * ctx.power
			local soar = math.max(0, math.sin(math.pi * (phase - 0.4) / 0.5)) * ctx.power
			for i, arc in arcs.near do
				arc(-6, -2, 56 + i * 6 + down * 8, 44 + i * 5, math.pi * 0.98, math.pi * 0.6, 4 * down)
			end
			for i, arc in arcs.far do
				arc(6, -8, 38 + i * 5 + down * 6, 32 + i * 4, math.pi * 0.02, math.pi * 0.4, 3.5 * down)
			end
			for i, wind in winds do
				wind.Visible = soar > 0.05
				if wind.Visible then
					local lane = (i - 3.5) * 14
					local drop = ((phase * 1.6 + i / 6) % 1) * 54
					Kit.aim(wind, lane, 20 + drop, lane + 4, 36 + drop, 2.5 * soar)
				end
			end
		end,
	}
end
