--!strict
-- Dragonfly (CLOUD NINE): long segmented teal body, four veined wings, big glinting eyes.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#2FB7A4", "#1B6E6A", "#9FF0E6", "#C8F4FF")

	local wings = {
		part(-15, -15, { "aaaaaa.", "akaaaaa", ".aaaaa." }, 0.45),
		part(6, -15, { ".aaaaaa", "aaaaaka", ".aaaaa." }, 0.45),
		part(-15, -9, { ".aaaaa", "aaaaka" }, 0.3),
		part(6, -9, { "aaaaa.", "akaaaa" }, 0.3),
	}
	local tail = Pixel.hinge(part(-30, 3, { "sbsbsbsbsb" }), 0, 4)
	part(0, 0, { ".bbb.", "bbbbb", ".bbb." })
	local eyes = part(15, -3, { ".ll.", "lkkl", "llll", ".ll." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			for _, wing in wings do
				Pixel.fade(wing, lift)
			end
			tail.Rotation = math.sin(t * 1.4) * 4 - flinch * 8
			eyes.Position = UDim2.fromOffset(15, -3 + math.sin(t * 2))
		end)
end
