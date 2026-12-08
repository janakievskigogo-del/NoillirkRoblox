--!strict
-- Noillirk Prime's fluke sheds a prismatic wake.
local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Parent.Screen)

local gold = Color3.fromHex("#FACC15")
local purple = Color3.fromHex("#8A6BE0")
local silver = Color3.fromHex("#F1F5F9")
local cyan = Color3.fromHex("#67E8F9")
local pink = Color3.fromHex("#F0ABFC")

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local model = ctx.body and ctx.body:FindFirstChildWhichIsA("Frame")
	local fluke = kit.bodyAnchor(ctx.body, "Fluke", ctx.back)
	local canvas = ctx.back.Parent
	if canvas and canvas:IsA("CanvasGroup") then
		-- Give the extended fluke and the particles it leaves downstream room below the original canvas.
		canvas.Size += UDim2.fromOffset(0, 72)
	end
	local colors = { cyan, pink, gold, purple, silver }
	local origins: { [number]: Vector2? } = {}
	local pending: { [number]: boolean? } = {}
	local clock = 0
	local canSpawn = false
	kit.particles(
		ctx.back,
		14,
		function(parent, i)
			return Screen.frame(parent, {
				Name = "PrimeStardust",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = colors[(i - 1) % #colors + 1],
			})
		end,
		function(frame, i, age, time)
			if pending[i] then
				pending[i] = nil
				-- Only the current render has a fluke position. Drop replays and extra spawns.
				if canSpawn and time == clock then
					origins[i] = fluke()
					canSpawn = false
				end
			end
			local origin = origins[i]
			frame.Visible = origin ~= nil
			if origin then
				local drift = Vector2.new(math.sin(i * 2.4) * 12, 10 + i % 5 * 3) * age
				local point = origin + drift
				local size = math.round((4 + i % 3) * (1 - 0.7 * age))
				frame.Position = UDim2.fromOffset(point.X, point.Y)
				frame.Size = UDim2.fromOffset(size, size)
				frame.Rotation = 45 + age * 50
				local extension = model and model:GetAttribute("PrimeExtension")
				local strength = if typeof(extension) == "number" then extension else 0
				frame.BackgroundTransparency = 1 - (1 - age) * strength
			end
		end,
		0.52,
		function(i)
			origins[i] = nil
			pending[i] = true
		end
	)
	return {
		frequency = 1.4,
		step = function(_dt, time)
			clock = time
			local state = ctx.state
			canSpawn = state == "ascent" or state == "sustain" or state == "decel"
		end,
		rest = function()
			clock = 0
		end,
	}
end
