--!strict
-- Dragonfly (CLOUD NINE): long segmented teal body, four veined wings, big glinting eyes.
-- Ascent: the body stays level while the wings shimmer faster and catch the light.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#2FB7A4", "#1B6E6A", "#9FF0E6", "#C8F4FF")

	local wings = {
		Pixel.hinge(part(-15, -15, { "aaaaaa.", "akaaaaa", ".aaaaa." }, 0.45), 3, -6),
		Pixel.hinge(part(6, -15, { ".aaaaaa", "aaaaaka", ".aaaaa." }, 0.45), 6, -6),
		Pixel.hinge(part(-15, -9, { ".aaaaa", "aaaaka" }, 0.3), 3, -3),
		Pixel.hinge(part(6, -9, { "aaaaa.", "akaaaa" }, 0.3), 6, -3),
	}
	local tail = Pixel.hinge(part(-30, 3, { "sbsbsbsbsb" }), 0, 4)
	part(0, 0, { ".bbb.", "bbbbb", ".bbb." })
	local eyes = part(15, -3, { ".ll.", "lkkl", "llll", ".ll." })

	return model,
		Pixel.motion(function(t, _energy, flinch, lift)
			local speed = 9 + 9 * lift
			for i, wing in wings do
				local side = if i % 2 == 1 then 1 else -1
				wing.Rotation = side * math.sin(t * speed + i) * (8 + 10 * lift)
				-- Climb: the spectacle's iridescent shimmer blur replaces the pixel wings.
				wing.Visible = lift < 0.3
			end
			tail.Rotation = math.sin(t * 1.4) * 4 - flinch * 8
			eyes.Position = UDim2.fromOffset(15, -3 + math.sin(t * 2))
		end)
end
