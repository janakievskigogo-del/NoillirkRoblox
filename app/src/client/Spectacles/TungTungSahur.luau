--!strict
local Kit = require(script.Parent.Kit)

local gold = Color3.fromHex("#FBBF24")
local pale = Color3.fromHex("#FFEDD5")
local orange = Color3.fromHex("#FB923C")
local strike = Kit.drumStrikePhase

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local bat = ctx.body and ctx.body:FindFirstChild("Mallet", true)
	local contact = kit.bodyAnchor(ctx.body, "Mallet", ctx.front, Vector2.new(14, 12))
	kit.emitter({
		kind = "ember",
		burstPhase = strike,
		burstEvery = 1,
		burst = 7,
		trickle = 0,
		direction = Vector2.new(0.63, -0.78),
		speed = 72,
		lifetime = 0.63,
		size = 6,
		offset = function()
			return contact()
		end,
		colors = { pale, gold, orange },
		layer = ctx.front,
	})
	return {
		frequency = Kit.drumFrequency,
		fullSpeed = true,
		impactAnchor = contact,
		step = function() end,
		afterBody = function(phase, alpha)
			if bat and bat:IsA("Frame") then
				local still = ctx.reduceMotion()
				local recovery = math.clamp((phase - strike) / (1 - strike), 0, 1)
				local swing = if still
					then -33
					elseif phase < strike then -52 + (phase / strike) ^ 2 * 100
					else 48 - recovery ^ 0.62 * 100
				local weight = if still then 1 else math.min(alpha * 8, 1)
				bat.Rotation += (swing - bat.Rotation) * weight
			end
		end,
	}
end
