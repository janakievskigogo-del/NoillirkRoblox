--!strict

local Art = {}

function Art.box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3): Frame
	local block = Instance.new("Frame")
	block.BorderSizePixel = 0
	block.BackgroundColor3 = color
	block.Position = UDim2.fromOffset(x, y)
	block.Size = UDim2.fromOffset(w, h)
	block.Parent = parent
	return block
end

return Art
