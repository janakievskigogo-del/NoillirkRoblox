--!strict
local Kit = require(script.Parent.Kit)

return function(kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local body = assert(ctx.body, "Monarch wings need a stage body")
	local model = assert(body:FindFirstChild("MonarchModel"), "Monarch wings need the thorax rig") :: Frame
	local wings = kit.group(ctx.back, 0, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = wings
	local bodyScale = body:FindFirstChildOfClass("UIScale")
	local pivot = Vector2.new(0.5, 0.5)
	local thorax = kit.bodyAnchor(body, model, ctx.back, pivot)
	local panels: { { folded: Frame, flight: Frame } } = {}
	for _, pair in model:GetChildren() do
		if pair.Name == "WingSurface" then
			for _, panel in pair:GetChildren() do
				if panel:IsA("Frame") then
					local flight = panel:Clone()
					flight.Name, flight.Parent = "WingSurface", wings
					table.insert(panels, { folded = panel, flight = flight })
				end
			end
		end
	end

	return {
		frequency = 1.1,
		step = function() end,
		afterBody = function()
			-- Keep the cloned wing pivots on the live thorax as the whole body bobs and tilts.
			scale.Scale = if bodyScale then bodyScale.Scale else 1
			local origin = thorax() - pivot * scale.Scale
			wings.Position = UDim2.fromOffset(origin.X, origin.Y)
			wings.Rotation = body.Rotation + model.Rotation
			for _, panel in panels do
				panel.flight.Position = panel.folded.Position
				panel.flight.Rotation = panel.folded.Rotation
			end
		end,
	}
end
