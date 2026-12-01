--!strict
-- Macaw (CLOUD NINE): red head and body, white face patch, curved beak, blue/yellow/green wing blocks, long tail.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D8352A", "#2F64C8", "#F2C230", "#3FA34D")

	local tail = Pixel.hinge(part(-6, 9, { ".bs", ".bs", "bs.", "bs.", "s..", "s.." }), 0, 9)
	part(-9, -6, { ".bbbb.", "bbbbbb", "bbbbbb", ".bbbb." })
	local head = part(0, -18, { ".bbb..", "bwwkb.", "bbwwkk", "..bbkk", "....k." })
	local wing = part(-21, -6, { "..ssss", ".sslll", "ssslla", "sslla.", ".la..." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			Pixel.fade(wing, lift)
			tail.Rotation = math.sin(t * 1.3) * 5 + lift * 10
			head.Position = UDim2.fromOffset(0, -18 + math.round(math.sin(t * 2.2)) + flinch * 2)
		end)
end
