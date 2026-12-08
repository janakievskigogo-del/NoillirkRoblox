--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)

local cobalt = Color3.fromHex("#315694")
local indigo = Color3.fromHex("#1D345E")
local sky = Color3.fromHex("#7CE7FF")
local gold = Color3.fromHex("#EBC374")

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#779FE2", "#343D86", "#D7EBFF", "#5FDEF3")

	-- IDLE wears the same rounded blue-cell solar arrays, gold struts and rocking tilt the climb spectacle draws.
	-- They fade out with `lift` as the spectacle's own set takes over.
	local axle = Kit.group(model, 0, -2)
	local panels: { Frame } = {}
	for _, side in { -1, 1 } do
		Kit.link(axle, Vector2.new(side * 12, 0), Vector2.new(side * 82, 0), gold, 0.12, 3)
		local mount = Kit.group(axle, side * 56, 0)
		local panel = Kit.soft(mount, 0, 0, 65, 21, indigo, 0.02)
		for col = 1, 5 do
			for row = 1, 2 do
				local cell = Kit.soft(panel, 0, 0, 1, 1, if (row + col) % 3 == 0 then sky else cobalt, 0.31)
				cell.Position = UDim2.fromScale((col - 0.5) / 5, (row - 0.5) / 2)
				cell.Size = UDim2.fromScale(0.17, 0.38)
			end
		end
		table.insert(panels, panel)
	end
	local fades: { { node: GuiObject | UIStroke, base: number } } = {}
	for _, node in axle:GetDescendants() do
		if node:IsA("GuiObject") then
			table.insert(fades, { node = node, base = node.BackgroundTransparency })
		elseif node:IsA("UIStroke") then
			table.insert(fades, { node = node, base = node.Transparency })
		end
	end

	part(-7, -9, { "..llll.", ".lbabab", "lblblab", "sbbbbbs", ".sssss." })
	local dish = part(-10, -21, { "l..a..", "ll..a.", ".llla.", "..s...", "..s..." })
	local signal = part(1, -22, { "..l", "l.." }, 0.4)

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.4) * 1.8 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			axle.Rotation = -13 + math.sin(t * 0.8) * 7
			for _, panel in panels do
				panel.Size = UDim2.fromOffset(65, 7 + 15 * math.abs(math.cos(t * 1.15)))
			end
			for _, fade in fades do
				if fade.node:IsA("UIStroke") then
					fade.node.Transparency = fade.base + (1 - fade.base) * lift
				else
					fade.node.BackgroundTransparency = fade.base + (1 - fade.base) * lift
				end
			end
			dish.Rotation = math.sin(t * 2) * 10 - 8 * lift
			Pixel.fade(signal, 0.5 + 0.5 * math.cos(t * 6))
			model.Rotation = math.sin(t * 2) * 4 - lift * 8 + flinch * 12
		end, { model = model, crouch = 2, rise = 3, pitch = -6, stopPitch = 15 })
end
