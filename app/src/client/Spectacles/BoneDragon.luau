--!strict
local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Parent.Screen)

local teal = Color3.fromHex("#5EEAD4")
local pale = Color3.fromHex("#CCFBF1")
local deep = Color3.fromHex("#0F766E")
local tau = math.pi * 2

local function hingeAt(parent: Frame?, x: number, y: number): Frame?
	if parent then
		for _, child in parent:GetChildren() do
			if child:IsA("Frame") and child.Position == UDim2.fromOffset(x, y) then
				return child
			end
		end
	end
	return nil
end

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	-- Resolve the mouth in the animated jaw's space so the flame follows opening and banking.
	local model = ctx.body and ctx.body:FindFirstChildWhichIsA("Frame")
	local jaw = hingeAt(hingeAt(model, 13, -18), 5, 3)
	local mouth = kit.bodyAnchor(ctx.body, jaw or "Jaw", ctx.front, Vector2.new(20, 2))
	local breath = kit.group(ctx.front, 0, 0)
	local stream: { Frame } = {}
	local core: { Frame } = {}
	local center = Vector2.new(0.5, 0.5)
	for i = 1, 4 do
		stream[i] = Screen.frame(breath, { AnchorPoint = center, BackgroundColor3 = teal:Lerp(deep, i / 5) })
		core[i] = Screen.frame(breath, { AnchorPoint = center, BackgroundColor3 = pale:Lerp(teal, i / 5) })
	end
	kit.emitter({
		kind = "wisp",
		burstPhase = 0.43,
		burstEvery = 1,
		burst = 5,
		trickle = 3,
		direction = Vector2.new(1, -0.32),
		speed = 70,
		gravity = -18,
		lifetime = 0.72,
		offset = function()
			return mouth() + Vector2.new(9, -3)
		end,
		size = 6,
		colors = { teal, pale, deep },
		layer = ctx.front,
	})
	return {
		frequency = 1.7,
		step = function() end,
		afterBody = function(phase)
			local origin = mouth()
			breath.Position = UDim2.fromOffset(origin.X, origin.Y)
			local energy = if ctx.reduceMotion() then 0.58 else 0.60 + 0.36 * math.sin((phase - 0.2) * tau)
			local lastX, lastY = 0, 0
			for i, flame in stream do
				local distance = i * (6 + energy * 6)
				local height = -distance * 0.35 + math.sin(phase * tau - i * 0.79) * i
				local width = (6 + energy * 7) * (1 - (i - 1) * 0.22)
				Kit.aim(flame, lastX, lastY, distance, height, width)
				Kit.aim(core[i], lastX, lastY, distance, height, width * 0.43)
				flame.BackgroundTransparency = 0.22 + i * 0.12
				core[i].BackgroundTransparency = 0.07 + i * 0.12
				lastX, lastY = distance, height
			end
		end,
	}
end
