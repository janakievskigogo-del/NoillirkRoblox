--!strict
local Kit = require(script.Parent.Kit)

local gold = Color3.fromHex("#FBBF24")
local pale = Color3.fromHex("#FFEDD5")
local orange = Color3.fromHex("#FB923C")
local strike = Kit.tungStrikePhase

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local arm = ctx.body and ctx.body:FindFirstChild("Mallet", true)
	local grip = ctx.body and ctx.body:FindFirstChild("BatGrip", true)
	-- Middle of the barrel, in the bat's own hinge space (follows both the arm and the bat angle).
	local contact = kit.bodyAnchor(ctx.body, "BatGrip", ctx.front, Vector2.new(1.5, 34.5))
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
		frequency = Kit.tungFrequency,
		fullSpeed = true,
		impactAnchor = contact,
		step = function() end,
		afterBody = function(phase, alpha)
			if arm and arm:IsA("Frame") and grip and grip:IsA("Frame") then
				local still = ctx.reduceMotion()
				local armAngle, batAngle = Kit.tungSwing(if still then 0 else phase)
				local weight = if still then 1 else math.min(alpha * 8, 1)
				arm.Rotation += (armAngle - arm.Rotation) * weight
				grip.Rotation += (batAngle - grip.Rotation) * weight
			end
		end,
	}
end
