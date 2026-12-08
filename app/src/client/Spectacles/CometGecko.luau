--!strict
local Kit = require(script.Parent.Kit)
local Ui = require(script.Parent.Parent.Ui)

local cyan = Color3.fromHex("#06B6D4")
local light = Color3.fromHex("#A5F3FC")
local gold = Color3.fromHex("#FEF08A")
local TAIL_LENGTH = 127
local TAIL_REACH = TAIL_LENGTH + 13

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local tail = kit.group(ctx.back, -11, 13)
	local scale: UIScale = Ui.make("UIScale", { Parent = tail })
	local showcase = ctx.body and ctx.body:FindFirstAncestor("Showcase")
	local canvas = ctx.back.Parent :: CanvasGroup
	local plasma = kit.ribbon(tail, 0, 0, TAIL_LENGTH, 13, 22, cyan, 12)
	local glow = kit.ribbon(tail, 0, 0, 110, 12, 10, light, 10)
	local core = kit.ribbon(tail, 2, -2, 103, 10, 5, gold, 10)
	local head = kit.soft(ctx.back, 0, 13, 42, 20, cyan, 0.43)
	kit.gradient(head, gold, cyan, 24)
	kit.emitter({
		kind = "star",
		burstPhase = 0.36,
		burstEvery = 1,
		burst = 5,
		trickle = 3,
		direction = Vector2.new(-1, 0.5),
		speed = 98,
		gravity = 0,
		lifetime = 0.85,
		size = 8,
		offset = Vector2.new(-30, 13),
		colors = { gold, light, cyan },
	})
	local lift, wave, sway = 0, 0, 0
	local function pose(alpha: number, phase: number, angle: number)
		scale.Scale = 0.6 + alpha * 0.4
		if showcase and showcase:IsA("GuiObject") then
			-- Fit the stream in the space behind the body on the clipped Shop stage.
			local stageScale = canvas.AbsoluteSize.X / canvas.Size.X.Offset
			if stageScale > 0 then
				local room = (ctx.back.AbsolutePosition.X - showcase.AbsolutePosition.X - 4) / stageScale
				scale.Scale =
					math.min(scale.Scale, math.max(0.01, (room + tail.Position.X.Offset) / TAIL_REACH))
			end
		end
		tail.Rotation = 157 + math.sin(angle) * (2 + alpha * 6)
		plasma(phase)
		glow(phase + 0.11)
		core(phase + 0.22)
		head.Rotation = -22
	end
	return {
		frequency = 1.6,
		idleVisibility = 0.75,
		step = function(dt, _clock, alpha)
			lift += (alpha - lift) * (1 - math.exp(-dt * 14))
			wave += dt * (1.2 + lift * 3.9)
			sway += dt * (1 + lift * 1.6)
			pose(lift, wave, sway)
		end,
		rest = function(alpha)
			lift, wave, sway = alpha, 0, 0
			pose(lift, 0, 0)
		end,
	}
end
