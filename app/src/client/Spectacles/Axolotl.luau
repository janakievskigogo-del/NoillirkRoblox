--!strict
local Kit = require(script.Parent.Kit)

local pinks = { Color3.fromHex("#FFF5FC"), Color3.fromHex("#FFB5D6"), Color3.fromHex("#FFD1E8") }

-- BALLOON BOOST: a burst of pink bubbles and upward air lines under the axolotl as it lifts off.
return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	kit.emitter({
		kind = "bubble",
		burstPhase = 0.04,
		burstEvery = 1,
		burst = 6,
		trickle = 1,
		direction = Vector2.new(0.15, -0.7),
		speed = 46,
		lifetime = 0.8,
		size = 5,
		offset = Vector2.new(-4, 44),
		colors = pinks,
	})
	local rig = kit.group(ctx.back, 0, 0)
	local lines = {}
	for i = 1, 4 do
		lines[i] = kit.link(rig, Vector2.zero, Vector2.new(0, 1), Color3.new(1, 1, 1), 0.2, 2)
		lines[i].Visible = false
	end

	return {
		frequency = 1.48,
		step = function(_dt: number, _clock: number, _alpha: number)
			local boost = math.max(0, math.cos(ctx.phase * math.pi * 2 * 0.5)) * ctx.power
			for i, line in lines do
				line.Visible = boost > 0.15
				if line.Visible then
					local x = (i - 2.5) * 11
					local drop = ((ctx.phase * 2 + i / 4) % 1) * 22
					Kit.aim(line, x, 34 + drop, x + 1, 52 + drop, 2 * boost)
				end
			end
		end,
	}
end
