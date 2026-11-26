--!strict

local RunService = game:GetService("RunService")

local WorldAnimator = {}

function WorldAnimator.connect(update: (number, number) -> ()): RBXScriptConnection
	local time = 0
	return RunService.RenderStepped:Connect(function(dt)
		local step = math.min(dt, 0.1)
		time += step
		update(step, time)
	end)
end

return WorldAnimator
